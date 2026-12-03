import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-020 — the Layer 3 self-host descriptor vocabulary
/// (arrrrny/zuraffa_core#66).
///
/// These types are the compile-time input the Layer 2 self-host emitters
/// consume. This suite pins every value-object facet (`==`, `hashCode`,
/// `toString`, field access) so the 100% mutation gate has no surviving mutant.
void main() {
  group('ZfaPersistenceDescriptor', () {
    test('exposes its kind and compares by value', () {
      const a = ZfaPersistenceDescriptor(ZfaPersistenceKind.hiveCe);
      const b = ZfaPersistenceDescriptor(ZfaPersistenceKind.hiveCe);
      const c = ZfaPersistenceDescriptor(ZfaPersistenceKind.sqlite);
      expect(a.kind, ZfaPersistenceKind.hiveCe);
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, ZfaPersistenceKind.hiveCe.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), 'ZfaPersistenceDescriptor(hiveCe)');
    });

    test('every persistence kind is present', () {
      expect(ZfaPersistenceKind.values, <ZfaPersistenceKind>[
        ZfaPersistenceKind.inMemory,
        ZfaPersistenceKind.hiveCe,
        ZfaPersistenceKind.sqlite,
        ZfaPersistenceKind.fileWal,
      ]);
    });
  });

  group('ZfaCapabilityDescriptor', () {
    test('exposes its kind and compares by value', () {
      const a = ZfaCapabilityDescriptor(ZfaCapabilityKind.clock);
      const b = ZfaCapabilityDescriptor(ZfaCapabilityKind.clock);
      const c = ZfaCapabilityDescriptor(ZfaCapabilityKind.session);
      expect(a.kind, ZfaCapabilityKind.clock);
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, ZfaCapabilityKind.clock.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), 'ZfaCapabilityDescriptor(clock)');
    });

    test('every capability kind is present', () {
      expect(ZfaCapabilityKind.values, <ZfaCapabilityKind>[
        ZfaCapabilityKind.clock,
        ZfaCapabilityKind.randomId,
        ZfaCapabilityKind.cryptoHash,
        ZfaCapabilityKind.i18n,
        ZfaCapabilityKind.session,
      ]);
    });
  });

  group('ZfaLinkDescriptor', () {
    test('exposes its kind and compares by value', () {
      const a = ZfaLinkDescriptor(ZfaLinkKind.isolate);
      const b = ZfaLinkDescriptor(ZfaLinkKind.isolate);
      const c = ZfaLinkDescriptor(ZfaLinkKind.socket);
      expect(a.kind, ZfaLinkKind.isolate);
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, ZfaLinkKind.isolate.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), 'ZfaLinkDescriptor(isolate)');
    });

    test('every link kind is present', () {
      expect(ZfaLinkKind.values, <ZfaLinkKind>[
        ZfaLinkKind.inProcess,
        ZfaLinkKind.isolate,
        ZfaLinkKind.socket,
      ]);
    });
  });

  group('ZfaDiBootstrapDescriptor', () {
    test('is a value-equal marker', () {
      const a = ZfaDiBootstrapDescriptor();
      const b = ZfaDiBootstrapDescriptor();
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, 0xD1B0);
      expect(a.toString(), 'ZfaDiBootstrapDescriptor()');
    });
  });

  group('ZfaTestingContract', () {
    test('is a value-equal marker', () {
      const a = ZfaTestingContract();
      const b = ZfaTestingContract();
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, 0x7EA5);
      expect(a.toString(), 'ZfaTestingContract()');
    });
  });

  group('ZfaWidgetBridgeDescriptor', () {
    test('exposes its widgetClass and compares by value', () {
      const a = ZfaWidgetBridgeDescriptor('CleanView');
      const b = ZfaWidgetBridgeDescriptor('CleanView');
      const c = ZfaWidgetBridgeDescriptor('ZfaSignalBuilder');
      expect(a.widgetClass, 'CleanView');
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, 'CleanView'.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), 'ZfaWidgetBridgeDescriptor(CleanView)');
    });
  });

  group('ZfaLayerSpec', () {
    ZfaLayerSpec sample() => const ZfaLayerSpec(
      publicExports: <String>['Result', 'ZfaContext'],
      persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
      capabilities: <ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
      ],
      links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
      diBootstrap: ZfaDiBootstrapDescriptor(),
      testing: ZfaTestingContract(),
      widgets: <ZfaWidgetBridgeDescriptor>[
        ZfaWidgetBridgeDescriptor('CleanView'),
      ],
    );

    test('exposes every field', () {
      final spec = sample();
      expect(spec.publicExports, <String>['Result', 'ZfaContext']);
      expect(spec.persistence.kind, ZfaPersistenceKind.inMemory);
      expect(spec.capabilities, hasLength(1));
      expect(spec.links.kind, ZfaLinkKind.inProcess);
      expect(spec.diBootstrap, isA<ZfaDiBootstrapDescriptor>());
      expect(spec.testing, isA<ZfaTestingContract>());
      expect(spec.widgets, hasLength(1));
    });

    test('compares by value and hashes equal for equal specs', () {
      final a = sample();
      final b = sample();
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a.hashCode,
        Object.hash(
          Object.hashAll(a.publicExports),
          a.persistence,
          Object.hashAll(a.capabilities),
          a.links,
          a.diBootstrap,
          a.testing,
          Object.hashAll(a.widgets),
        ),
      );
      expect(
        a.toString(),
        'ZfaLayerSpec(2 exports, persistence: inMemory, '
        '1 capabilities, links: inProcess, 1 widgets)',
      );
    });

    test('same-length lists with a different element are unequal', () {
      const base = ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      const diffExports = ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaSignal'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      const diffCaps = ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.session),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      const diffWidgets = ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('ZfaSignalBuilder'),
        ],
      );
      expect(base, isNot(diffExports));
      expect(base, isNot(diffCaps));
      expect(base, isNot(diffWidgets));
    });

    test('differs when any axis differs', () {
      final base = sample();
      final otherExports = const ZfaLayerSpec(
        publicExports: <String>['Result'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      final otherPersistence = const ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.sqlite),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      final otherCaps = const ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      final otherLinks = const ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.socket),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[
          ZfaWidgetBridgeDescriptor('CleanView'),
        ],
      );
      final otherWidgets = const ZfaLayerSpec(
        publicExports: <String>['Result', 'ZfaContext'],
        persistence: ZfaPersistenceDescriptor(ZfaPersistenceKind.inMemory),
        capabilities: <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor(ZfaCapabilityKind.clock),
        ],
        links: ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: ZfaDiBootstrapDescriptor(),
        testing: ZfaTestingContract(),
        widgets: <ZfaWidgetBridgeDescriptor>[],
      );

      expect(base, isNot(otherExports));
      expect(base, isNot(otherPersistence));
      expect(base, isNot(otherCaps));
      expect(base, isNot(otherLinks));
      expect(base, isNot(otherWidgets));
    });

    test('list equality is length-sensitive, not identity-only', () {
      const empty1 = <String>[];
      const empty2 = <String>[];
      final a = ZfaLayerSpec(
        publicExports: empty1,
        persistence: const ZfaPersistenceDescriptor(
          ZfaPersistenceKind.inMemory,
        ),
        capabilities: const [],
        links: const ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: const ZfaDiBootstrapDescriptor(),
        testing: const ZfaTestingContract(),
        widgets: const [],
      );
      final b = ZfaLayerSpec(
        publicExports: empty2,
        persistence: const ZfaPersistenceDescriptor(
          ZfaPersistenceKind.inMemory,
        ),
        capabilities: const [],
        links: const ZfaLinkDescriptor(ZfaLinkKind.inProcess),
        diBootstrap: const ZfaDiBootstrapDescriptor(),
        testing: const ZfaTestingContract(),
        widgets: const [],
      );
      // Distinct-but-equal const lists are element-wise equal.
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('capability service contracts', () {
    test('are implementable and expose their operations', () async {
      final clock = _FixedClock(DateTime.utc(2026, 1, 1));
      expect(clock.now(), DateTime.utc(2026, 1, 1));
      await clock.sleep(const Duration(seconds: 1));

      final ids = _SeqRandomId();
      expect(ids.nextId(), 'id-0');
      expect(ids.nextId(), 'id-1');

      final hash = _UpperHash();
      expect(hash.sha256(<int>[1, 2, 3]), 'AABBCC');

      final i18n = _MapI18n(<String, String>{'greeting': 'hello'});
      expect(i18n.activeLocale, 'en');
      expect(i18n.t('greeting'), 'hello');
      expect(i18n.t('missing', <String, Object?>{'x': 1}), 'missing');

      final session = _MemorySession();
      expect(session.read('k'), isNull);
      await session.write('k', 'v');
      expect(session.read('k'), 'v');
      await session.clear();
      expect(session.read('k'), isNull);
    });
  });
}

final class _FixedClock implements ClockService {
  _FixedClock(this._now);
  final DateTime _now;
  @override
  DateTime now() => _now;
  @override
  Future<void> sleep(Duration duration) async {}
}

final class _SeqRandomId implements RandomIdService {
  var _i = 0;
  @override
  String nextId() => 'id-${_i++}';
}

final class _UpperHash implements CryptoHashService {
  @override
  String sha256(List<int> bytes) => 'aabbcc'.toUpperCase();
}

final class _MapI18n implements I18nService {
  _MapI18n(this._table);
  final Map<String, String> _table;
  @override
  String get activeLocale => 'en';
  @override
  String t(String key, [Map<String, Object?>? params]) => _table[key] ?? key;
}

final class _MemorySession implements SessionService {
  final Map<String, String> _data = <String, String>{};
  @override
  String? read(String key) => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
  @override
  Future<void> clear() async => _data.clear();
}
