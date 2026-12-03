import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-020 — the Layer 3 self-host service vocabulary (the `Service -> Provider`
/// interfaces the Layer 2 factories consume).
///
/// The contracts are pure interfaces: a Layer 2 factory codes against them and a
/// host supplies the concrete provider. These tests pin the method shapes by
/// implementing each contract with a fake and exercising every member, so a
/// signature change is a deliberate edit here.
void main() {
  group('ClockService', () {
    test('now() and sleep() are the contract surface', () async {
      final clock = _FakeClock();
      expect(clock.now(), _epoch);
      await clock.sleep(const Duration(milliseconds: 1));
      expect(clock.slept, const Duration(milliseconds: 1));
    });
  });

  group('RandomIdService', () {
    test('nextId() is the contract surface', () {
      final ids = _FakeRandomId();
      expect(ids.nextId(), 'id-0');
      expect(ids.nextId(), 'id-1');
    });
  });

  group('CryptoHashService', () {
    test('sha256(bytes) is the contract surface', () {
      final hash = _FakeCryptoHash();
      expect(hash.sha256(<int>[1, 2, 3]), 'deadbeef');
      expect(hash.lastInput, <int>[1, 2, 3]);
    });
  });

  group('I18nService', () {
    test('t(key, params) and activeLocale are the contract surface', () {
      final i18n = _FakeI18n();
      expect(i18n.activeLocale, 'en');
      expect(i18n.t('greeting', <String, Object?>{'name': 'Ada'}), 'hi Ada');
      expect(i18n.lastKey, 'greeting');
      expect(i18n.lastParams, <String, Object?>{'name': 'Ada'});
    });
  });

  group('SessionService', () {
    test('read / write / clear are the contract surface', () {
      final session = _FakeSession();
      session.write('theme', 'dark');
      expect(session.read('theme'), 'dark');
      expect(session.read('missing'), isNull);
      session.clear();
      expect(session.read('theme'), isNull);
    });
  });
}

final _epoch = DateTime.fromMillisecondsSinceEpoch(0);

final class _FakeClock implements ClockService {
  Duration? slept;

  @override
  DateTime now() => _epoch;

  @override
  Future<void> sleep(Duration duration) async => slept = duration;
}

final class _FakeRandomId implements RandomIdService {
  int _n = 0;

  @override
  String nextId() => 'id-${_n++}';
}

final class _FakeCryptoHash implements CryptoHashService {
  List<int>? lastInput;

  @override
  String sha256(List<int> bytes) {
    lastInput = bytes;
    return 'deadbeef';
  }
}

final class _FakeI18n implements I18nService {
  String? lastKey;
  Map<String, Object?>? lastParams;

  @override
  String get activeLocale => 'en';

  @override
  String t(String key, [Map<String, Object?>? params]) {
    lastKey = key;
    lastParams = params;
    return 'hi ${params?['name']}';
  }
}

final class _FakeSession implements SessionService {
  final Map<String, Object?> _data = <String, Object?>{};

  @override
  Object? read(String key) => _data[key];

  @override
  void write(String key, Object? value) => _data[key] = value;

  @override
  void clear() => _data.clear();
}
