import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

final class _CountingPort implements ZfaPlatformPort {
  int disposeCount = 0;

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

void main() {
  group('ZfaPlatformPortRegistry', () {
    late int created;
    late ZfaPlatformPortRegistry<_CountingPort> registry;

    _CountingPort create() {
      created++;
      return _CountingPort();
    }

    setUp(() {
      created = 0;
      registry = ZfaPlatformPortRegistry<_CountingPort>(create);
    });

    test('creates the port lazily and caches it', () {
      expect(created, 0);
      final port = registry.port;
      expect(created, 1);
      expect(identical(registry.port, port), isTrue);
      expect(created, 1);
    });

    test('register replaces the cached port without creating one', () {
      final injected = _CountingPort();
      registry.register(injected);
      expect(identical(registry.port, injected), isTrue);
      expect(created, 0);
    });

    test('resetForTesting disposes the current port and forgets it', () async {
      final first = registry.port;
      await registry.resetForTesting();
      expect(first.disposeCount, 1);
      final second = registry.port;
      expect(identical(second, first), isFalse);
      expect(created, 2);
    });

    test('resetForTesting with no port creates and disposes nothing', () async {
      await registry.resetForTesting();
      expect(created, 0);
    });

    test(
      'dispose disposes the port exactly once and closes the registry',
      () async {
        final port = registry.port;
        await registry.dispose();
        await registry.dispose();
        expect(port.disposeCount, 1);
        expect(() => registry.port, throwsStateError);
        expect(() => registry.register(_CountingPort()), throwsStateError);
        await expectLater(registry.resetForTesting(), throwsStateError);
      },
    );

    test('dispose with no port is a no-op', () async {
      await registry.dispose();
      expect(created, 0);
    });
  });
}
