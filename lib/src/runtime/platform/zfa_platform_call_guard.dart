/// The guarded invocation seam for platform/FFI/WASM calls: every call is
/// bounded by its `ZfaContext` and answers a typed `Result` instead of
/// throwing (zuraffa_core#362).
///
/// A federated adapter's method is an async boundary in both directions: it
/// receives a caller's [ZfaContext] and it calls into native code that can
/// throw anything. [ZfaPlatformCallGuard] is the one place that combination is
/// handled, so no adapter has to re-derive it:
///
/// - the context is checked BEFORE the call (a cancelled or expired call never
///   reaches the platform);
/// - the await is bounded by the context's deadline;
/// - the context is checked AFTER the call (a value or error that arrived
///   after a cancel is discarded in favour of the abort failure);
/// - every thrown error is mapped through [ZfaPlatformFailureMapper], so the
///   method's `Future<Result<T, AppFailure>>` never completes with an error.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_platform_failure_mapper.dart';

/// Runs one platform/FFI/WASM invocation under a [ZfaContext] and answers a
/// typed [Result] for every outcome.
///
/// It is stateless configuration (the mapper it classifies with), so a `const`
/// instance is the canonical one:
///
/// ```dart
/// Future<Result<int, AppFailure>> readBattery() =>
///     const ZfaPlatformCallGuard().run(
///       () => _channel.invokeMethod<int>('readBattery')!,
///       context: context,
///     );
/// ```
@immutable
final class ZfaPlatformCallGuard {
  /// Creates a guard that classifies errors with [mapper].
  const ZfaPlatformCallGuard({this.mapper = const ZfaPlatformFailureMapper()});

  /// The taxonomy every thrown error is mapped through.
  final ZfaPlatformFailureMapper mapper;

  /// Invokes [invoke] under [context].
  ///
  /// The three context dimensions are enforced in the kernel's order
  /// (cancellation, deadline, budget):
  ///
  /// 1. PRE-FLIGHT: a context that is already done answers its abort failure
  ///    without invoking [invoke] at all.
  /// 2. IN-FLIGHT: the await races the context's cancellation and, when the
  ///    context carries a deadline, a timer on the context's own clock; a
  ///    cancelled call answers `CancelledFailure` and one that outlives its
  ///    deadline answers a timeout failure, both promptly and without waiting
  ///    on the platform call.
  /// 3. POST-FLIGHT: a call that completed after the context became done
  ///    answers the abort failure instead of its value or mapped error.
  ///
  /// A synchronous throw from [invoke], a faulted future and an expired
  /// deadline all leave through the same [ZfaPlatformFailureMapper] path, so
  /// the returned future never completes with an error.
  Future<Result<T, AppFailure>> run<T>(
    Future<T> Function() invoke, {
    required ZfaContext context,
  }) async {
    final preflight = context.abortFailure;
    if (preflight != null) {
      return Result.err(preflight);
    }
    Future<T> pending;
    try {
      pending = invoke();
    } on Object catch (error) {
      final abortFailure = context.abortFailure;
      if (abortFailure != null) {
        return Result.err(abortFailure);
      }
      return mapper.map(error);
    }
    // From here the invocation is in flight: a cancellation listener and a
    // clock timer settle the race, and `pending.ignore()` keeps a late
    // rejection from surfacing as an unhandled error.
    final abort = Completer<AppFailure>();
    final detach = context.cancellation.addCancelListener(() {
      _completeAbort(abort, context);
    });
    Timer? deadlineTimer;
    try {
      final remaining = _remaining(context);
      if (remaining != null) {
        deadlineTimer = context.clock.createTimer(remaining, () {
          _completeAbort(abort, context);
        });
      }
      final value = await Future.any<Result<T, AppFailure>>(
        <Future<Result<T, AppFailure>>>[
          pending.then(
            (value) => Result.ok(value),
            onError: (Object error, StackTrace stackTrace) =>
                mapper.map<T>(error),
          ),
          abort.future.then((failure) => Result.err(failure)),
        ],
      );
      final postflight = context.abortFailure;
      if (postflight != null && value.isOk) {
        // The context became done after the value arrived: the abort
        // supersedes the late value (unchanged post-flight contract).
        return Result.err(postflight);
      }
      return value;
    } on Object catch (error) {
      final abortFailure = context.abortFailure;
      if (abortFailure != null) {
        return Result.err(abortFailure);
      }
      return mapper.map(error);
    } finally {
      pending.ignore();
      detach();
      deadlineTimer?.cancel();
    }
  }

  /// Completes [abort] once, with the context's current abort failure — a
  /// `CancelledFailure` on cancellation or a `TimeoutFailure` on an expired
  /// deadline — never twice.
  static void _completeAbort(Completer<AppFailure> abort, ZfaContext context) {
    if (abort.isCompleted) return;
    abort.complete(
      context.abortFailure ??
          const CancelledFailure(message: 'Operation cancelled'),
    );
  }

  /// The time left before [context]'s deadline on its own clock, or `null`
  /// when it carries none.
  static Duration? _remaining(ZfaContext context) =>
      context.deadline?.difference(context.clock.now);
}
