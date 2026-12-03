import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-020 — the Layer 3 self-host descriptor vocabulary the Layer 2 factories
/// consume (`ZfaLayerSpec` + sub-descriptors).
///
/// The variant descriptors are enums (value semantics, exhaustive switches); the
/// structural descriptors are `@immutable` value objects with value equality.
/// These tests pin the variant sets, the value semantics and the field wiring.
void main() {
  group('ZfaPersistenceDescriptor', () {
    test('declares exactly the four backends', () {
      expect(ZfaPersistenceDescriptor.values, <ZfaPersistenceDescriptor>[
        ZfaPersistenceDescriptor.inMemory,
        ZfaPersistenceDescriptor.hiveCe,
        ZfaPersistenceDescriptor.sqlite,
        ZfaPersistenceDescriptor.fileWal,
      ]);
    });
  });

  group('ZfaCapabilityDescriptor', () {
    test('declares exactly the five capabilities', () {
      expect(ZfaCapabilityDescriptor.values, <ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.clock,
        ZfaCapabilityDescriptor.randomId,
        ZfaCapabilityDescriptor.cryptoHash,
        ZfaCapabilityDescriptor.i18n,
        ZfaCapabilityDescriptor.session,
      ]);
    });
  });

  group('ZfaLinkDescriptor', () {
    test('declares exactly the three transports', () {
      expect(ZfaLinkDescriptor.values, <ZfaLinkDescriptor>[
        ZfaLinkDescriptor.inProcess,
        ZfaLinkDescriptor.isolate,
        ZfaLinkDescriptor.socket,
      ]);
    });
  });

  group('ZfaDiBootstrapDescriptor', () {
    test('value equality, hashCode and toString reflect the fields', () {
      // Non-const instances: distinct objects with equal fields, so `identical`
      // is false and the field comparison (not the identity short-circuit) runs.
      final a = ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap');
      final b = ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap');
      final eager = ZfaDiBootstrapDescriptor(
        entrypoint: 'bootstrap',
        eagerSingletons: false,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // Pins the field order: a swapped-argument hash would differ.
      expect(a.hashCode, Object.hash('bootstrap', true));
      expect(a.eagerSingletons, isTrue);
      expect(a, isNot(eager));
      expect(a, isNot(Object()));
      expect(a.toString(), contains('bootstrap'));
    });
  });

  group('ZfaTestingContract', () {
    test('value equality, hashCode and toString reflect the fields', () {
      final a = ZfaTestingContract();
      final b = ZfaTestingContract();
      final lean = ZfaTestingContract(deterministicClock: false);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // A field-differing instance pins the hash argument order (both defaults
      // are `true`, so a symmetric pair would survive an argument swap).
      expect(lean.hashCode, Object.hash(true, false));
      expect(a.injectFakes, isTrue);
      expect(a.deterministicClock, isTrue);
      expect(a, isNot(lean));
      expect(a.toString(), contains('injectFakes'));
    });
  });

  group('ZfaWidgetBridgeDescriptor', () {
    test('value equality, hashCode and toString reflect the fields', () {
      final a = ZfaWidgetBridgeDescriptor(mountPoint: 'app');
      final b = ZfaWidgetBridgeDescriptor(mountPoint: 'app');
      final cold = ZfaWidgetBridgeDescriptor(
        mountPoint: 'app',
        hotReload: false,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, Object.hash('app', true));
      expect(a.hotReload, isTrue);
      expect(a, isNot(cold));
      expect(a.toString(), contains('app'));
    });
  });

  group('ZfaLayerSpec', () {
    final spec = ZfaLayerSpec(
      publicExports: <String>['ZfaLayerSpec', 'ClockService'],
      persistence: ZfaPersistenceDescriptor.sqlite,
      capabilities: ZfaCapabilityDescriptor.clock,
      links: ZfaLinkDescriptor.isolate,
      diContract: ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
      testingContract: ZfaTestingContract(),
      flutterBridge: ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
    );

    test('wires every sub-descriptor through', () {
      expect(spec.publicExports, <String>['ZfaLayerSpec', 'ClockService']);
      expect(spec.persistence, ZfaPersistenceDescriptor.sqlite);
      expect(spec.capabilities, ZfaCapabilityDescriptor.clock);
      expect(spec.links, ZfaLinkDescriptor.isolate);
      expect(
        spec.diContract,
        const ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
      );
      expect(spec.testingContract, const ZfaTestingContract());
      expect(
        spec.flutterBridge,
        const ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
      );
    });

    test('value equality compares the export list structurally', () {
      final same = ZfaLayerSpec(
        publicExports: <String>['ZfaLayerSpec', 'ClockService'],
        persistence: ZfaPersistenceDescriptor.sqlite,
        capabilities: ZfaCapabilityDescriptor.clock,
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
        testingContract: ZfaTestingContract(),
        flutterBridge: ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
      );
      expect(spec, same);
      expect(spec.hashCode, same.hashCode);
      expect(spec, isNot(Object()));
    });

    test('a different export list is unequal (length and element)', () {
      final shorter = ZfaLayerSpec(
        publicExports: <String>['ZfaLayerSpec'],
        persistence: ZfaPersistenceDescriptor.sqlite,
        capabilities: ZfaCapabilityDescriptor.clock,
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
        testingContract: ZfaTestingContract(),
        flutterBridge: ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
      );
      final otherElement = ZfaLayerSpec(
        publicExports: <String>['ZfaLayerSpec', 'RandomIdService'],
        persistence: ZfaPersistenceDescriptor.sqlite,
        capabilities: ZfaCapabilityDescriptor.clock,
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
        testingContract: ZfaTestingContract(),
        flutterBridge: ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
      );
      expect(spec, isNot(shorter));
      expect(spec, isNot(otherElement));
    });

    test('each sub-descriptor field is compared', () {
      ZfaLayerSpec patched({
        ZfaPersistenceDescriptor? persistence,
        ZfaCapabilityDescriptor? capabilities,
        ZfaLinkDescriptor? links,
        ZfaDiBootstrapDescriptor? diContract,
        ZfaTestingContract? testingContract,
        ZfaWidgetBridgeDescriptor? flutterBridge,
      }) => ZfaLayerSpec(
        publicExports: spec.publicExports,
        persistence: persistence ?? spec.persistence,
        capabilities: capabilities ?? spec.capabilities,
        links: links ?? spec.links,
        diContract: diContract ?? spec.diContract,
        testingContract: testingContract ?? spec.testingContract,
        flutterBridge: flutterBridge ?? spec.flutterBridge,
      );

      expect(
        spec,
        isNot(patched(persistence: ZfaPersistenceDescriptor.hiveCe)),
      );
      expect(spec, isNot(patched(capabilities: ZfaCapabilityDescriptor.i18n)));
      expect(spec, isNot(patched(links: ZfaLinkDescriptor.socket)));
      expect(
        spec,
        isNot(
          patched(
            diContract: const ZfaDiBootstrapDescriptor(entrypoint: 'other'),
          ),
        ),
      );
      expect(
        spec,
        isNot(
          patched(
            testingContract: const ZfaTestingContract(injectFakes: false),
          ),
        ),
      );
      expect(
        spec,
        isNot(
          patched(
            flutterBridge: const ZfaWidgetBridgeDescriptor(mountPoint: 'other'),
          ),
        ),
      );
    });

    test('toString names the spec', () {
      expect(spec.toString(), contains('ZfaLayerSpec'));
      expect(spec.toString(), contains('sqlite'));
    });
  });

  group('ZfaMisuseError', () {
    test('value equality, hashCode and toString reflect the fields', () {
      // Non-const instances: distinct objects with equal fields, so `identical`
      // is false and the field comparison (not the identity short-circuit) runs.
      final a = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'bootstrap',
      );
      final b = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'bootstrap',
      );
      final other = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'call run first',
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // Pins the field order: a swapped-argument hash would differ.
      expect(a.hashCode, Object.hash('resolve before bootstrap', 'bootstrap'));
      expect(a.message, 'resolve before bootstrap');
      expect(a.fixHint, 'bootstrap');
      expect(a, isNot(other));
      expect(a, isNot(Object()));
      expect(
        a,
        isNot(ZfaMisuseError('duplicate registration', fixHint: 'bootstrap')),
      );
      expect(a.toString(), contains('resolve before bootstrap'));
      expect(a.toString(), contains('bootstrap'));
    });

    test('is a throwable Exception (so emitted hosts can throw it)', () {
      const error = ZfaMisuseError('x', fixHint: 'y');
      expect(error, isA<Exception>());
      expect(
        () => throw error,
        throwsA(isA<ZfaMisuseError>().having((e) => e.fixHint, 'fixHint', 'y')),
      );
    });
  });
}
