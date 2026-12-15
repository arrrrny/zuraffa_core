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

  group('SecureCredentialService', () {
    test('read / write / delete are the async contract surface', () async {
      final credentials = _FakeSecureCredentials();
      expect((await credentials.read('token')).valueOrNull, isNull);
      expect((await credentials.write('token', 'secret')).isOk, isTrue);
      expect((await credentials.read('token')).valueOrNull, 'secret');
      expect((await credentials.delete('token')).isOk, isTrue);
      expect((await credentials.read('token')).valueOrNull, isNull);
      expect(
        (await credentials.delete('token')).isOk,
        isTrue,
        reason: 'deleting an absent key is a no-op success',
      );
    });
  });

  group('IdempotencyOwnerService', () {
    test('ownerId is the contract surface', () {
      final owner = _FakeIdempotencyOwner();
      expect(owner.ownerId, 'host-1-boot');
    });
  });

  group('SchedulerService', () {
    test('schedule / tick are the contract surface', () async {
      final scheduler = _FakeScheduler();
      var fired = 0;
      final cancellation = scheduler.schedule(
        const Duration(milliseconds: 5),
        () => fired++,
      );
      expect(cancellation, isA<ZfaCancellation>());
      scheduler.elapse(const Duration(milliseconds: 4));
      expect(fired, 0, reason: 'the delay has not elapsed yet');
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(fired, 1);
      scheduler.elapse(const Duration(milliseconds: 5));
      expect(fired, 1, reason: 'a scheduled callback fires once');

      final cancelled = scheduler.schedule(
        const Duration(milliseconds: 1),
        () => fired++,
      );
      cancelled.cancel();
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(fired, 1, reason: 'a cancelled schedule never fires');

      var lateFired = 0;
      final late = scheduler.schedule(
        const Duration(milliseconds: 5),
        () => lateFired++,
      );
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(
        lateFired,
        0,
        reason: 'the delay is relative to the schedule time, not to t=0',
      );
      scheduler.elapse(const Duration(milliseconds: 4));
      expect(lateFired, 1);
      late.cancel();

      expect(
        await scheduler.tick(const Duration(milliseconds: 1)).first,
        _epoch,
      );
    });
  });

  group('TelemetrySinkService', () {
    test('record / flush are the contract surface', () async {
      final sink = _FakeTelemetrySink();
      final record = TelemetryRecord.fromTrusted(
        name: 'http.request',
        timestamp: _epoch,
        severity: TelemetrySeverity.info,
        attributes: <String, Object?>{'status': 200},
        traceId: 'trace-1',
      );
      sink.record(record);
      expect(sink.recorded, <TelemetryRecord>[record]);

      final live = ZfaContext.root();
      expect((await sink.flush(context: live)).isOk, isTrue);
      expect(sink.lastContext, same(live));

      final cancelled = ZfaContext.root(
        cancellation: CancellationToken()..cancel(),
      );
      expect((await sink.flush(context: cancelled)).isErr, isTrue);
      expect(sink.lastContext, same(cancelled));
    });
  });

  group('KeyValueStore', () {
    test('read / write / watch are the contract surface', () async {
      final store = _FakeKeyValueStore();
      final missing = await store.read('missing');
      expect(missing.isOk, isTrue);
      expect(missing.valueOrNull, isNull);

      final written = await store.write('theme', 'dark');
      expect(written.isOk, isTrue);
      expect((await store.read('theme')).valueOrNull, 'dark');
      final theme = store.watch('theme');
      expect(theme.value, 'dark');
      expect(identical(store.watch('theme'), theme), isTrue);

      final locale = store.watch('locale');
      expect(identical(locale, theme), isFalse);
      await store.write('locale', 'en');
      expect(locale.value, 'en');
      expect(
        theme.value,
        'dark',
        reason: 'a write to one key does not signal another key',
      );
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

final class _FakeSecureCredentials implements SecureCredentialService {
  final Map<String, String> _secrets = <String, String>{};

  @override
  Future<Result<String?, AppFailure>> read(String key) async =>
      Result<String?, AppFailure>.ok(_secrets[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, String secret) async {
    _secrets[key] = secret;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  Future<Result<void, AppFailure>> delete(String key) async {
    _secrets.remove(key);
    return Result<void, AppFailure>.ok(null);
  }
}

final class _FakeIdempotencyOwner implements IdempotencyOwnerService {
  @override
  String get ownerId => 'host-1-boot';
}

/// A manual scheduler: time only moves through [elapse], so the test is
/// deterministic and never waits on a real timer.
final class _FakeScheduler implements SchedulerService {
  final List<(Duration, void Function(), CancellationToken)> _pending =
      <(Duration, void Function(), CancellationToken)>[];
  Duration _elapsed = Duration.zero;

  @override
  ZfaCancellation schedule(Duration delay, void Function() fire) {
    final token = CancellationToken();
    // Due at `now + delay`: a callback scheduled after the clock advanced
    // must not fire on the next elapse just because `delay <= elapsed`.
    _pending.add((_elapsed + delay, fire, token));
    return token;
  }

  /// Advances the fake clock by [by], firing every due, uncancelled callback.
  void elapse(Duration by) {
    _elapsed += by;
    for (final (dueAt, fire, token) in List.of(_pending)) {
      if (!token.isCancelled && dueAt <= _elapsed) {
        _pending.remove((dueAt, fire, token));
        fire();
      }
    }
  }

  @override
  Stream<DateTime> tick(Duration period) => Stream<DateTime>.value(_epoch);
}

final class _FakeTelemetrySink implements TelemetrySinkService {
  final List<TelemetryRecord> recorded = <TelemetryRecord>[];
  ZfaContext? lastContext;

  @override
  void record(TelemetryRecord record) => recorded.add(record);

  @override
  Future<Result<void, AppFailure>> flush({required ZfaContext context}) async {
    lastContext = context;
    final failure = context.abortFailure;
    return failure == null
        ? Result<void, AppFailure>.ok(null)
        : Result<void, AppFailure>.err(failure);
  }
}

final class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, Object?> _data = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _watched =
      <String, ZfaSignal<Object?>>{};

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_data[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _data[key] = value;
    _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, value)).value =
        value;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, _data[key]));
}
