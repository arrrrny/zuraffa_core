import 'dart:async';

/// The outcome of a bounded, coordinated shutdown (issue #345).
///
/// `drainAndClose` is the one shutdown contract the durable seams share: stop
/// accepting new work, give what is already running a budget to finish, then
/// release. The enum is how a caller tells a clean quit from a budget that ran
/// out under load.
enum ZfaDrainOutcome {
  /// Every in-flight unit settled inside the budget.
  drained,

  /// The budget expired with work still running: the seam released what it
  /// could (a buffered run, a queued item), and the rest was left to settle on
  /// its own (a running handler is never torn down mid-flight).
  timedOut,
}

/// Awaits [work] at most [timeout], answering which [ZfaDrainOutcome] applies.
///
/// A failure of [work] counts as settled: a shutdown must not rethrow the error
/// of the work it was waiting for. [work] is `null` when nothing is in flight,
/// which drains at once.
Future<ZfaDrainOutcome> zfaAwaitDrain(
  Future<void>? work,
  Duration timeout,
) async {
  if (work == null) return ZfaDrainOutcome.drained;
  try {
    await work.timeout(timeout);
    return ZfaDrainOutcome.drained;
  } on TimeoutException {
    return ZfaDrainOutcome.timedOut;
  } on Object {
    return ZfaDrainOutcome.drained;
  }
}
