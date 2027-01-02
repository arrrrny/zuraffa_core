import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

/// Thrown by [_RecordingHarness.fail] to abort the current test body after the
/// failure has been recorded, like `package:test`'s `fail`.
final class _HarnessAbort implements Exception {
  const _HarnessAbort(this.message);

  final String message;

  @override
  String toString() => 'HarnessAbort: $message';
}

/// A [ZfaConformanceHarness] that records tests instead of running them and
/// records assertion failures instead of throwing, so one test can assert on
/// the exact verdict the conformance suite produced.
final class _RecordingHarness {
  _RecordingHarness() {
    harness = ZfaConformanceHarness(
      group: (description, body) => body(),
      test: (description, body) => _tests.add((description, body)),
      expectEqual: (actual, expected, {reason}) {
        if (actual != expected) {
          _failures.add(
            '${reason ?? 'expectEqual'}: expected <$expected>, actual <$actual>',
          );
        }
      },
      fail: (message) {
        _failures.add(message);
        throw _HarnessAbort(message);
      },
    );
  }

  late final ZfaConformanceHarness harness;
  final List<(String, FutureOr<void> Function())> _tests =
      <(String, FutureOr<void> Function())>[];
  final List<String> _failures = <String>[];

  /// The descriptions of every registered test, in registration order.
  List<String> get testNames => <String>[for (final test in _tests) test.$1];

  /// Runs every registered test body and answers the recorded failures.
  Future<List<String>> run() async {
    for (final (_, body) in _tests) {
      try {
        await body();
      } on _HarnessAbort {
        // Already recorded by `fail`.
      } on Object catch (error) {
        _failures.add('unexpected error: $error');
      }
    }
    return List<String>.of(_failures);
  }
}

final class _ConformingPort implements ZfaPlatformPort {
  int disposeCount = 0;

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

final class _ConformingModule extends ZfaModule {
  Timer? _oneShot;
  Timer? _periodic;

  @override
  String get id => 'conforming';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    _oneShot = Timer(const Duration(hours: 1), () {});
    _periodic = Timer.periodic(const Duration(hours: 1), (_) {});
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    _oneShot?.cancel();
    _periodic?.cancel();
    _oneShot = null;
    _periodic = null;
  }
}

final class _ConformingSubject implements ZfaPlatformConformanceSubject {
  final _ConformingPort port = _ConformingPort();
  @override
  final _ConformingModule module = _ConformingModule();

  @override
  String get name => 'conforming';

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final context = ZfaContext.root();
    context.cancellation.cancel();
    return context;
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return const Ok<Object?, AppFailure>(null);
  }

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    StateError('native'): zfaPlatformNativeErrorCode,
  };

  @override
  ZfaPlatformPort? registerWith() => port;

  @override
  int get liveResourceCount => 0;
}

final class _LeakyModule extends ZfaModule {
  Timer? periodic;

  @override
  String get id => 'leaky';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    periodic = Timer.periodic(const Duration(hours: 1), (_) {});
    return Result.err(AppFailure.unexpected(message: 'start failed'));
  }

  @override
  Future<void> stop() async {}

  /// Releases the deliberately leaked timer so the self-test can finish.
  void cancelTimers() {
    periodic?.cancel();
    periodic = null;
  }
}

final class _LeakySubject implements ZfaPlatformConformanceSubject {
  @override
  final _LeakyModule module = _LeakyModule();

  @override
  String get name => 'leaky';

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() => ZfaContext.root();

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async =>
      const Ok<Object?, AppFailure>('value');

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    // Deliberately misclassified: a native error declared as a channel one.
    StateError('native'): zfaPlatformChannelErrorCode,
  };

  @override
  ZfaPlatformPort? registerWith() => null;

  @override
  int get liveResourceCount => 1;
}

/// A module that starts, serves and stops cleanly — it arms a one-shot and a
/// periodic timer on [start] and cancels both on [stop], so it leaks nothing
/// while it was live.
final class _DenyingModule extends ZfaModule {
  Timer? _oneShot;
  Timer? _periodic;

  @override
  String get id => 'denying';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    _oneShot = Timer(const Duration(hours: 1), () {});
    _periodic = Timer.periodic(const Duration(hours: 1), (_) {});
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    _oneShot?.cancel();
    _periodic?.cancel();
    _oneShot = null;
    _periodic = null;
  }
}

/// A conforming platform module that legitimately answers a typed denial on a
/// live context — no native platform host is registered in a bare unit test —
/// while still starting and stopping cleanly and leaking no timer or resource.
/// The conformance suite must accept it: an `invoke` answering a typed failure
/// is not a defect (issue #907 — the old precondition demanded `Ok` and
/// rejected exactly such a module).
final class _DenyingButConformingSubject
    implements ZfaPlatformConformanceSubject {
  @override
  final _DenyingModule module = _DenyingModule();
  final _ConformingPort port = _ConformingPort();

  @override
  String get name => 'denying-conforming';

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final context = ZfaContext.root();
    context.cancellation.cancel();
    return context;
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort); // cancelled → CancelledFailure
    // No native host: a typed denial, not Ok and not a raw exception.
    return Result.err(
      AppFailure.unexpected(message: 'No native host for the platform'),
    );
  }

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    StateError('native'): zfaPlatformNativeErrorCode,
  };

  @override
  ZfaPlatformPort? registerWith() => port;

  @override
  int get liveResourceCount => 0;
}

void main() {
  group('ZfaPlatformConformanceSuite', () {
    test('registers the checklist and passes a conforming subject', () async {
      final recording = _RecordingHarness();
      ZfaPlatformConformanceSuite(
        harness: recording.harness,
        subject: _ConformingSubject(),
      ).run();

      expect(recording.testNames, <String>[
        'registerWith() binds a platform port',
        'a cancelled context answers a typed CancelledFailure',
        'every platform error maps to a typed failure',
        'ZfaModule.stop() is idempotent and leaks no timers',
      ]);
      expect(await recording.run(), isEmpty);
    });

    test('reports every broken contract of a non-conforming subject', () async {
      final subject = _LeakySubject();
      final recording = _RecordingHarness();
      ZfaPlatformConformanceSuite(
        harness: recording.harness,
        subject: subject,
      ).run();

      final failures = await recording.run();
      subject.module.cancelTimers();

      expect(failures, <String>[
        'registerWith() must bind a platform port',
        'a cancelled context must answer a failure: expected <false>, actual <true>',
        'a cancelled context must answer a CancelledFailure: expected <true>, actual <false>',
        'a platform error must map to its declared failure code: expected <platform_channel_error>, actual <platform_native_error>',
        'the module must start for its teardown to be proven: expected <true>, actual <false>',
        'stop() must leave no active timer: expected <0>, actual <1>',
        'stop() must release every live resource: expected <0>, actual <1>',
      ]);
    });

    test('passes a conforming module that denies on a live context without a host (#907)', () async {
      // The module starts, serves and stops cleanly and leaks nothing, but its
      // invoke answers a typed denial on a live context (no native host). The
      // suite must accept it; requiring invoke == Ok rejected exactly such a
      // conforming module (issue #907, introduced in dev.73).
      final recording = _RecordingHarness();
      ZfaPlatformConformanceSuite(
        harness: recording.harness,
        subject: _DenyingButConformingSubject(),
      ).run();

      expect(await recording.run(), isEmpty);
    });
  });
}
