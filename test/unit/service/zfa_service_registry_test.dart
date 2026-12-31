import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

/// zuraffa_core#346 — the typed service locator contract `ZfaContainer`
/// implements, and the kernel scope that proves it.
void main() {
  const stringKey = ZfaServiceKey<String>('session');
  const otherStringKey = ZfaServiceKey<String>('theme');
  const intKey = ZfaServiceKey<int>('session');

  group('ZfaServiceKey', () {
    test('is equal by name and value type', () {
      const same = ZfaServiceKey<String>('session');
      expect(stringKey, same);
      expect(stringKey.hashCode, same.hashCode);
      expect(stringKey, isNot(otherStringKey));
      expect(
        stringKey,
        isNot(intKey),
        reason: 'the same name under another value type is another service',
      );
      expect(stringKey.toString(), 'ZfaServiceKey<String>(session)');
    });

    test('is symmetric and type-exact under covariant spelling', () {
      const objectKey = ZfaServiceKey<Object>('session');
      expect(stringKey, isNot(objectKey));
      expect(objectKey, isNot(stringKey));
      expect(stringKey.hashCode, isNot(objectKey.hashCode));
    });

    test('hashes the value type and the name in that order', () {
      // `Object.hash` combines its arguments in order, so a swapped pair is a
      // different hash: pin the order, not just the inequality between keys.
      expect(stringKey.hashCode, Object.hash(ZfaServiceKey<String>, 'session'));
      expect(
        otherStringKey.hashCode,
        Object.hash(ZfaServiceKey<String>, 'theme'),
      );
    });
  });

  group('ZfaServiceScope', () {
    test('resolves a registered instance and reports it registered', () {
      final scope = ZfaServiceScope();
      scope.register(stringKey, 'token');
      expect(scope.isRegistered(stringKey), isTrue);
      expect(scope.resolve(stringKey), 'token');
      expect(scope.maybeResolve(stringKey), 'token');
      expect(scope.isRegistered(otherStringKey), isFalse);
      expect(scope.maybeResolve(otherStringKey), isNull);
    });

    test('resolve names the fix when absent', () {
      final scope = ZfaServiceScope();
      expect(
        () => scope.resolve(stringKey),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'No service registered for ZfaServiceKey<String>(session) '
                '--> fix: register it on this scope or an ancestor '
                '(register(key, service) / registerLazy(key, factory)).',
          ),
        ),
      );
    });

    test('a lazy service is created once and cached', () {
      final scope = ZfaServiceScope();
      var calls = 0;
      scope.registerLazy(stringKey, (resolving) {
        calls++;
        expect(resolving, same(scope));
        return 'lazy';
      });
      expect(scope.isRegistered(stringKey), isTrue);
      expect(scope.resolve(stringKey), 'lazy');
      expect(scope.resolve(stringKey), 'lazy');
      expect(calls, 1);
    });

    test('a direct registration replaces a lazy one, and vice versa', () {
      final scope = ZfaServiceScope();
      scope.registerLazy(stringKey, (_) => 'lazy');
      scope.register(stringKey, 'direct');
      expect(scope.resolve(stringKey), 'direct');

      scope.registerLazy(stringKey, (_) => 'lazy-again');
      expect(scope.resolve(stringKey), 'lazy-again');
    });

    test('a child sees its parent and shadows it without touching it', () {
      final root = ZfaServiceScope();
      root.register(stringKey, 'root');
      final child = root.child();
      expect(child.resolve(stringKey), 'root');
      expect(child.isRegistered(stringKey), isTrue);

      child.register(stringKey, 'child');
      expect(child.resolve(stringKey), 'child');
      expect(root.resolve(stringKey), 'root');
      child.dispose();
      expect(child.resolve(stringKey), 'root');
    });

    test('a parent lazy service is created in the parent, once', () {
      final root = ZfaServiceScope();
      var calls = 0;
      root.registerLazy(stringKey, (_) {
        calls++;
        return 'shared';
      });
      final first = root.child();
      final second = root.child();
      expect(first.resolve(stringKey), 'shared');
      expect(second.resolve(stringKey), 'shared');
      expect(calls, 1);
    });

    test('dispose releases own registrations and refuses new ones', () {
      final scope = ZfaServiceScope();
      scope.register(stringKey, 'token');
      scope.dispose();
      expect(scope.isRegistered(stringKey), isFalse);
      expect(scope.maybeResolve(stringKey), isNull);
      expect(
        () => scope.register(stringKey, 'again'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => scope.registerLazy(stringKey, (_) => 'again'),
        throwsA(isA<StateError>()),
      );
      scope.dispose();
    });

    test('a covariant key never resolves another type registration', () {
      final scope = ZfaServiceScope();
      scope.register(stringKey, 'token');
      expect(
        scope.maybeResolve(const ZfaServiceKey<Object>('session')),
        isNull,
      );
      expect(
        () => scope.resolve(const ZfaServiceKey<Object>('session')),
        throwsA(isA<StateError>()),
      );
    });

    test('a cyclic lazy registration fails with a named error', () {
      final scope = ZfaServiceScope();
      scope.registerLazy(
        stringKey,
        (resolving) => resolving.resolve(stringKey),
      );
      expect(
        () => scope.resolve(stringKey),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains(
              'Cyclic lazy service registration for '
              'ZfaServiceKey<String>(session)',
            ),
          ),
        ),
      );
      scope.register(stringKey, 'direct');
      expect(scope.resolve(stringKey), 'direct');
    });

    test('a lazy factory that throws is retried, not mistaken for a cycle', () {
      final scope = ZfaServiceScope();
      var attempts = 0;
      scope.registerLazy(stringKey, (_) {
        attempts++;
        if (attempts == 1) {
          throw StateError('transient factory failure');
        }
        return 'recovered';
      });
      expect(
        () => scope.resolve(stringKey),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'transient factory failure',
          ),
        ),
      );
      // The failed key must leave the in-flight set: a retry runs the factory
      // again instead of reporting a cycle that never existed.
      expect(scope.resolve(stringKey), 'recovered');
      expect(attempts, 2);
    });

    test('a registered nullable service resolves as null, not absent', () {
      final scope = ZfaServiceScope();
      const nullableKey = ZfaServiceKey<String?>('optional');
      scope.register<String?>(nullableKey, null);
      expect(scope.isRegistered(nullableKey), isTrue);
      expect(scope.maybeResolve(nullableKey), isNull);
      expect(scope.resolve(nullableKey), isNull);
    });
  });

  group('ZfaServiceScope disposed-scope hardening (#693)', () {
    test('opening a child of a disposed scope throws the disposed error', () {
      final root = ZfaServiceScope();
      root.dispose();
      expect(() => root.child(), throwsStateError);
    });

    test('a lazy creation that disposes its scope does not leave the key resolvable', () {
      final root = ZfaServiceScope();
      final child = root.child();
      const key = ZfaServiceKey<String>('doomed');
      child.registerLazy<String>(key, (scope) {
        scope.dispose(); // disposes its own scope mid-creation
        return 'late';
      });
      expect(child.maybeResolve(key), 'late');
      // The entry must not be resurrected into the disposed scope, so a second
      // resolve must not find it cached there.
      expect(() => child.resolve<String>(key), throwsStateError);
      root.dispose();
    });
  });
}
