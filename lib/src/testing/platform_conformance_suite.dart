/// The reusable platform conformance suite every federated
/// `*_platform_interface` and OS implementation package runs
/// (zuraffa_core#362).
///
/// Platform adapters (`_android`, `_ios`, `_macos`, `_linux`, `_web`) drift
/// silently because nothing exercises them the same way twice: a
/// `registerWith()` that never binds the real adapter, a cancelled context
/// that escapes as a raw exception, an error that skips the taxonomy, a
/// `stop()` that leaks a timer. [ZfaPlatformConformanceSuite] pins those four
/// contracts once, in the kernel, and each implementation supplies only the
/// small [ZfaPlatformConformanceSubject] adapter that knows how to drive it.
///
/// Like the storage conformance suites, this library has zero dependency on
/// `package:test`: [ZfaConformanceHarness] carries the caller's framework, so
/// the same suite runs under `package:test`, `flutter_test` or any other
/// runner.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../durable/module/zfa_module.dart';
import '../runtime/context/zfa_context.dart';
import '../runtime/failure/app_failure.dart';
import '../runtime/failure/result.dart';
import '../runtime/platform/zfa_platform_failure_mapper.dart';
import '../runtime/platform/zfa_platform_port.dart';
import 'conformance/harness.dart';

/// The implementation-specific adapter a platform package writes so
/// [ZfaPlatformConformanceSuite] can drive it.
///
/// Everything here is the package's OWN wiring: the suite owns the assertions,
/// the subject owns how to reach the implementation. An FFI package's
/// [platformErrors] are its native error shapes; a federated plugin's
/// [registerWith] runs its generated binding.
abstract interface class ZfaPlatformConformanceSubject {
  /// The implementation's name, used in test descriptions.
  String get name;

  /// The module whose teardown the suite drives.
  ///
  /// It must be startable in isolation (no app composition), because the
  /// suite starts it once to give [ZfaModule.stop] something to release.
  ZfaModule get module;

  /// A fresh, live context for the suite's calls.
  ZfaContext liveContext();

  /// A context whose cancellation has already been requested.
  ZfaContext cancelledContext();

  /// Invokes the platform operation under test through the implementation's
  /// guarded entry point.
  ///
  /// It is the real call, not a mock: the suite's cancellation check is only
  /// meaningful if this is the path an application takes.
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context);

  /// The error shapes this platform can throw, one representative each,
  /// mapped to the [AppFailure.code] the canonical taxonomy must classify it
  /// as.
  ///
  /// The suite maps every entry through [ZfaPlatformFailureMapper] and
  /// requires the declared code, so a shape the taxonomy cannot classify (a
  /// raw `Object` with no failure) or misclassifies (a missing-plugin error
  /// landing in `UnexpectedFailure`) is caught here rather than in an
  /// application.
  Map<Object, String> get platformErrors;

  /// Runs the implementation's `registerWith()` and answers the port it
  /// bound, or `null` when it bound none.
  ///
  /// Returning `null` is the exact defect the check exists for: a
  /// `registerWith()` that silently binds nothing looks registered and is
  /// not.
  ZfaPlatformPort? registerWith();

  /// How many live resources (timers, stream subscriptions, native handles)
  /// the implementation holds at this instant.
  ///
  /// The suite reads it after [ZfaModule.stop] and requires zero: the count
  /// is the implementation's own probe, and reporting it honestly is part of
  /// the contract.
  int get liveResourceCount;
}

/// The platform conformance checklist, run through a caller-supplied
/// [ZfaConformanceHarness].
@immutable
final class ZfaPlatformConformanceSuite {
  /// Creates the suite for [subject], registering into [harness].
  const ZfaPlatformConformanceSuite({
    required this.harness,
    required this.subject,
  });

  /// The caller's test-framework adapter.
  final ZfaConformanceHarness harness;

  /// The implementation under test.
  final ZfaPlatformConformanceSubject subject;

  /// Registers the four conformance checks as tests in [harness].
  ///
  /// They run in this order and share the one [subject] instance:
  ///
  /// 1. `registerWith()` binds a port;
  /// 2. a cancelled context answers a typed cancellation failure;
  /// 3. every declared platform error maps to a typed failure;
  /// 4. `ZfaModule.stop()` is idempotent and leaks no timer or live resource.
  void run() {
    harness.group('ZfaPlatform conformance: ${subject.name}', () {
      harness.test('registerWith() binds a platform port', () {
        harness.expectNotNull(
          subject.registerWith(),
          reason: 'registerWith() must bind a platform port',
        );
      });

      harness.test(
        'a cancelled context answers a typed CancelledFailure',
        () async {
          final result = await subject.invoke(subject.cancelledContext());
          harness.expectFalse(
            result.isOk,
            reason: 'a cancelled context must answer a failure',
          );
          harness.expectTrue(
            result.errorOrNull is CancelledFailure,
            reason: 'a cancelled context must answer a CancelledFailure',
          );
        },
      );

      harness.test('every platform error maps to a typed failure', () {
        // An empty table would make the mapping below vacuous: zero entries,
        // zero assertions, green. Require at least one declared shape first.
        harness.expectTrue(
          subject.platformErrors.isNotEmpty,
          reason:
              'subject.platformErrors must declare at least one error '
              'shape; an empty map would make this check vacuous',
        );
        const mapper = ZfaPlatformFailureMapper();
        for (final entry in subject.platformErrors.entries) {
          final result = mapper.map<Object?>(entry.key);
          harness.expectEqual(
            result.errorOrNull?.code,
            entry.value,
            reason: 'a platform error must map to its declared failure code',
          );
        }
      });

      harness.test('ZfaModule.stop() is idempotent and leaks no timers', () async {
        final ledger = _TimerLedger();
        await runZoned(() async {
          final context = subject.liveContext();
          try {
            final started = await subject.module.start(context);
            harness.expectTrue(
              started.isOk,
              reason: 'the module must start for its teardown to be proven',
            );
            // Exercise the invoke path on a live context BEFORE teardown so the
            // leak proof covers a module that has actually served a call.
            // The answer may be Ok OR a typed failure — a platform module
            // legitimately denies (e.g. no native host) in a bare environment
            // — but it must not escape as a raw exception. Requiring Ok here
            // rejected conforming modules (#907, regressed in dev.73).
            final live = await subject.invoke(context);
            if (!live.isOk && live.errorOrNull is! AppFailure) {
              harness.fail(
                'invoke() on a live context must answer a typed Result '
                '(Ok or a typed AppFailure), got a raw error: $live',
              );
            }
          } finally {
            await subject.module.stop();
            await subject.module.stop();
          }
          // Assertions outside the finally: a start/invoke failure must not
          // be masked by passing teardown assertions.
          harness.expectEqual(
            ledger.activeCount,
            0,
            reason: 'stop() must leave no active timer',
          );
          harness.expectEqual(
            subject.liveResourceCount,
            0,
            reason: 'stop() must release every live resource',
          );
        }, zoneSpecification: ledger.specification);
      });
    });
  }
}

/// Counts the timers the teardown creates in its zone and that are still
/// active afterwards.
///
/// A zone intercepts timer creation (`Timer`, `Timer.periodic`) without the
/// implementation cooperating, so a timer a module forgets to cancel is
/// observed as a leak. An already-fired one-shot timer is not a leak
/// ([Timer.isActive] is false), while a live periodic timer is.
final class _TimerLedger {
  final List<Timer> _timers = <Timer>[];

  ZoneSpecification get specification => ZoneSpecification(
    createTimer: (self, parent, zone, duration, callback) =>
        _track(parent.createTimer(zone, duration, callback)),
    createPeriodicTimer: (self, parent, zone, period, callback) =>
        _track(parent.createPeriodicTimer(zone, period, callback)),
  );

  Timer _track(Timer timer) {
    _timers.add(timer);
    return timer;
  }

  int get activeCount => _timers.where((timer) => timer.isActive).length;
}
