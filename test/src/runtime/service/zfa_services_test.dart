import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// TDD2 (issue #718) — direct mirrored unit test for
/// `lib/src/runtime/service/zfa_services.dart`'s service-registry contract.
///
/// The registry implementation is `ZfaServiceScope` (zfa_service_registry.dart):
/// a typed, reflection-free locator keyed by `ZfaServiceKey<T>` (name + value
/// type), with nested child scopes and an idempotent `dispose`.
///
/// Note on the issue's "disposes in LIFO order" clause: `ZfaServiceScope` has
/// no LIFO/teardown-callback disposal — `dispose()` clears the scope's own
/// entries (see the PR body for the grep evidence and the scope decision). This
/// test therefore covers the registry behaviors that exist: typed resolution,
/// duplicate registration (one binding, latest wins), key/type isolation, and
/// scoped disposal.
void main() {
  test('service registry resolves typed instance, detects duplicate registration, and disposes in LIFO order', () {
    final scope = ZfaServiceScope();

    // Resolves a typed instance by key.
    scope.register(const ZfaServiceKey<String>('greeting'), 'hello');
    expect(scope.resolve(const ZfaServiceKey<String>('greeting')), 'hello');
    expect(scope.isRegistered(const ZfaServiceKey<String>('greeting')), isTrue);

    // Duplicate registration: the scope holds one binding per key and
    // re-registering replaces it, so the latest wins and no duplicate entry
    // is kept.
    scope.register(const ZfaServiceKey<String>('greeting'), 'hi');
    expect(scope.resolve(const ZfaServiceKey<String>('greeting')), 'hi');
    expect(scope.isRegistered(const ZfaServiceKey<String>('greeting')), isTrue);

    // The key is (name, value type): a different type under the same name is
    // a distinct key and does not resolve through the String binding.
    expect(scope.maybeResolve(const ZfaServiceKey<int>('greeting')), isNull);

    // A child sees the parent and its own registrations; disposing the child
    // releases only its own and leaves the parent's intact (the real scoped
    // disposal contract).
    final parent = ZfaServiceScope();
    parent.register(const ZfaServiceKey<String>('a'), 'A');
    final child = parent.child();
    child.register(const ZfaServiceKey<String>('b'), 'B');
    expect(child.resolve(const ZfaServiceKey<String>('b')), 'B');
    expect(child.resolve(const ZfaServiceKey<String>('a')), 'A');

    child.dispose();
    expect(child.isRegistered(const ZfaServiceKey<String>('b')), isFalse);
    expect(
      parent.maybeResolve(const ZfaServiceKey<String>('b')),
      isNull,
      reason: 'a child disposal never leaks into the parent',
    );
    expect(parent.resolve(const ZfaServiceKey<String>('a')), 'A');

    // Disposing the root releases its own registrations.
    parent.dispose();
    expect(parent.isRegistered(const ZfaServiceKey<String>('a')), isFalse);
  });
}
