import '../../runtime/context/zfa_context.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import 'zfa_wal_journal.dart';

/// Runs one journaled intent under a [ZfaContext] (ZFC-014).
///
/// The supervisor is decoupled from concrete use cases: the caller supplies
/// the runner that dispatches an intent to the use case that handles it, the
/// same shape the reaction bus uses (ZFC-005). One [ZfaSupervisor.run] call is
/// one journaled command.
typedef ZfaWalHandler =
    Future<Result<Object?, AppFailure>> Function(
      Object? intent,
      ZfaContext context,
    );

/// A write-ahead-log supervisor for `@ZorphyIntent` commands (ZFC-014).
///
/// The supervisor is the write-ahead discipline around a [ZfaWalHandler]: it
/// [run]s a command by first journaling the intent as a [pending] record —
/// the intent is durable *before* any side effect — then invoking the handler
/// and committing the record on success. A handler failure leaves the record
/// [pending], so a later [recover] replays exactly the commands that did not
/// finish.
///
/// Recovery is **bounded** by [recoveryBound]: [recover] replays at most that
/// many pending records per pass, committing each that now succeeds and
/// leaving the rest for the next pass, so a restart after a long outage makes
/// steady, fixed-size progress instead of re-running the whole backlog at once.
///
/// The supervisor holds no hidden state beyond its journal and bound, so two
/// supervisors wired to the same journal recover the same pending tail in the
/// same order.
final class ZfaSupervisor {
  /// Creates a supervisor over [journal] that runs intents through [handler],
  /// replaying at most [recoveryBound] pending records per [recover] pass.
  ZfaSupervisor({
    required ZfaWalHandler handler,
    required ZfaWalJournal journal,
    this.recoveryBound = 64,
  }) : _handler = handler,
       _journal = journal;

  final ZfaWalHandler _handler;
  final ZfaWalJournal _journal;

  /// The maximum number of pending records one [recover] pass replays.
  final int recoveryBound;

  /// The journal this supervisor writes to and recovers from.
  ZfaWalJournal get journal => _journal;

  /// Journals [intent] as pending, runs it through the handler, and commits
  /// the record on success; a handler failure leaves the record pending.
  Future<Result<Object?, AppFailure>> run(
    Object? intent,
    ZfaContext context,
  ) async {
    final record = _journal.append(intent);
    final outcome = await _handler(intent, context);
    switch (outcome) {
      case Ok():
        _journal.commit(record.sequence);
      case Err():
        break;
    }
    return outcome;
  }

  /// Replays up to [recoveryBound] pending records through the handler,
  /// committing each that succeeds and leaving the rest pending.
  ///
  /// Returns the records this pass replayed in sequence order. The replay is
  /// bounded: a backlog larger than [recoveryBound] is drained over several
  /// passes, never in one unbounded sweep.
  ///
  /// A pass that replays nothing returns `Ok([])`. That is also what a pass
  /// over an empty journal returns, so a caller monitoring for a stuck backlog
  /// (every handler failing) distinguishes the two by the journal: after a
  /// zero-replay pass, [ZfaSupervisor.journal].pending is non-empty exactly
  /// when records were left behind. No separate signal is needed.
  Future<Result<List<ZfaWalRecord>, AppFailure>> recover(
    ZfaContext context,
  ) async {
    final batch = _journal.recover(maxRecords: recoveryBound);
    final replayed = <ZfaWalRecord>[];
    for (final record in batch) {
      final outcome = await _handler(
        _journal.intentAt(record.sequence),
        context,
      );
      switch (outcome) {
        case Ok():
          // `commit` cannot fail here: `record` came from this journal's own
          // pending batch and the journal is append-only (no removal API), so
          // the sequence is always present. The record is therefore committed
          // the moment the handler succeeds — adding it to `replayed` is sound.
          _journal.commit(record.sequence);
          replayed.add(record);
        case Err():
          break;
      }
    }
    return Result<List<ZfaWalRecord>, AppFailure>.ok(replayed);
  }
}
