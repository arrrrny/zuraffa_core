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
  /// 2. IN-FLIGHT: when the context carries a deadline, the await is bounded
  ///    by the time remaining on the context's clock; a call that outlives it
  ///    answers a timeout failure.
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
    try {
      final pending = invoke();
      final remaining = _remaining(context);
      final value = remaining == null
          ? await pending
          : await pending.timeout(remaining);
      final postflight = context.abortFailure;
      if (postflight != null) {
        return Result.err(postflight);
      }
      return Result.ok(value);
    } on Object catch (error) {
      final abort = context.abortFailure;
      if (abort != null) {
        return Result.err(abort);
      }
      return mapper.map(error);
    }
  }

  /// The time left before [context]'s deadline on its own clock, or `null`
  /// when it carries none.
  static Duration? _remaining(ZfaContext context) =>
      context.deadline?.difference(context.clock.now);
}
