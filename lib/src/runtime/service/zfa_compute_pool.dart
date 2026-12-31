import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// The off-main-isolate execution seam (issue #349).
///
/// Heavy JSON decoding, large store queries and large document parsing can
/// starve the frame budget when they run on the UI isolate. A [ZfaComputePool]
/// is the runtime's one port for moving that work elsewhere: Layer 1 owns the
/// contract, and Layer 3 backs it with a reusable background isolate pool that
/// cancels or drops stale work through the [ZfaContext] it is handed.
///
/// The contract is deliberately pure: [run] takes the input and the pure
/// function that consumes it, so a provider is free to serialize both to an
/// isolate, run them inline, or replay them from a cache. A test provider
/// ([InlineComputePool]) runs the work on the calling isolate, which keeps a
/// proof synchronous and deterministic while production code path stays the
/// same.
abstract interface class ZfaComputePool {
  /// Runs [work] over [input] and answers its typed outcome.
  ///
  /// [context] is the ambient execution context of the caller. A context that
  /// is already done (cancelled, past its deadline, or out of budget) answers
  /// `Err` carrying [ZfaContext.abortFailure] and [work] never runs; a live
  /// context lets the provider observe cancellation while the work is in
  /// flight.
  ///
  /// A [work] callback that throws is normalized through [AppFailure.from], so
  /// a raw exception never crosses this boundary (AGENTS.md rule 4).
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  });
}

/// The synchronous, in-process [ZfaComputePool].
///
/// [work] runs inline on the calling isolate, so the ordering, the timing and
/// the exceptions are exactly the caller's own. This is the provider a Layer 2
/// test wires in place of the isolate pool: the same call site runs
/// deterministically under test and off the main isolate in production.
final class InlineComputePool implements ZfaComputePool {
  /// Creates the in-process provider.
  const InlineComputePool();

  @override
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  }) async {
    final failure = context?.abortFailure;
    if (failure != null) {
      return Err<O, AppFailure>(failure);
    }
    try {
      final value = work(input);
      final abort = context?.abortFailure;
      if (abort != null) {
        return Err<O, AppFailure>(abort);
      }
      return Ok<O, AppFailure>(value);
    } on ZfaContextAbortedException catch (aborted) {
      return Err<O, AppFailure>(aborted.failure);
    } on Object catch (error, stackTrace) {
      return Err<O, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }
}
