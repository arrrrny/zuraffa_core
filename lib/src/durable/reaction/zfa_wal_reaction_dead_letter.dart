import 'package:zuraffa_core/runtime.dart';

import '../wal/zfa_wal_journal.dart';

/// A [ZfaReactionDeadLetter] journaled in the write-ahead log, so a reaction
/// hop lost to a crash is replayed after a restart (zuraffa_core#241).
///
/// One entry is one pending [ZfaWalRecord] under [recordIntentName]; the
/// intent is persisted through the caller's [ZfaReactionIntentCodec], and the
/// failure through its own generated wire codec. [remove] commits the record,
/// so a replayed entry is never read back. The removal follows the replay: a
/// crash in between replays the hop again on the next
/// [ZfaSupervisor.recover], so replay is at-least-once and the runner must be
/// idempotent on the entry.
final class ZfaWalReactionDeadLetter implements ZfaReactionDeadLetter {
  ZfaWalReactionDeadLetter(this.journal, {required this.intentCodec});

  /// The journal the entries are persisted in.
  final ZfaWalJournal journal;

  /// The codec the arbitrary reaction intent is persisted through.
  final ZfaReactionIntentCodec intentCodec;

  /// The journaled intent name every dead-letter record carries.
  static const String recordIntentName = 'zfa.reaction.deadLetter';

  @override
  Future<String> write(ZfaReactionDeadLetterEntry entry) async {
    final record = await journal.appendWire(
      intentName: recordIntentName,
      wirePayload: <String, Object?>{
        'reactionId': entry.reactionId,
        'intentName': entry.intentName,
        'intent': intentCodec.encode(entry.intent),
        'failure': entry.failure.toWire(),
        'attempts': entry.attempts,
      },
      replaySafe: true,
    );
    return record.recordId;
  }

  @override
  Future<List<ZfaReactionDeadLetterEntry>> readAll() async {
    final records = await journal.readUncommitted();
    final entries = <ZfaReactionDeadLetterEntry>[];
    for (final record in records) {
      if (record.intentName == recordIntentName) {
        entries.add(_decode(record));
      }
    }
    return List<ZfaReactionDeadLetterEntry>.unmodifiable(entries);
  }

  @override
  Future<void> remove(String entryId) => journal.markCommitted(entryId);

  /// Rebuilds one entry from its journaled [record].
  ///
  /// The WAL digest already proved the payload was not corrupted in flight; a
  /// record that still does not decode (a legacy shape, a field of the wrong
  /// type, an intent the codec refuses) is reported as an entry carrying an
  /// [AppFailure.unexpected], never thrown, so one bad record cannot stop the
  /// replay of the others. A field that cannot be read falls back to a safe
  /// default (empty intent name, `null` intent, one attempt).
  ZfaReactionDeadLetterEntry _decode(ZfaWalRecord record) {
    final wire = record.wirePayload;
    final intentName = wire['intentName'];
    final reactionId = wire['reactionId'];
    final attempts = wire['attempts'];
    final name = intentName is String ? intentName : '';
    final safeReactionId = reactionId is String ? reactionId : null;
    final safeAttempts = attempts is int ? attempts : 1;
    // The digest proves the payload was not corrupted since it was journaled;
    // verify it before the codec runs so a tampered payload is reported as
    // corrupt instead of being replayed (#114, #678).
    final actualDigest = ZfaWalJournal.computeIntentDigest(wire);
    if (actualDigest != record.intentDigest) {
      return ZfaReactionDeadLetterEntry(
        entryId: record.recordId,
        intentName: name,
        intent: null,
        failure: StorageFailure.fromTrusted(
          code: 'corrupt_wal_intent_payload',
          isRetryable: false,
          message:
              'WAL record "${record.recordId}" intentDigest mismatch: '
              'stored "${record.intentDigest}" but payload hashes to '
              '"$actualDigest"',
        ),
        reactionId: safeReactionId,
        attempts: safeAttempts,
      );
    }
    try {
      return ZfaReactionDeadLetterEntry(
        entryId: record.recordId,
        intentName: name,
        intent: intentCodec.decode(
          name,
          wire['intent']! as Map<String, Object?>,
        ),
        failure:
            appFailureFromWireChecked(wire['failure']! as Map<String, Object?>)
                .valueOrNull ??
            AppFailure.unexpected(message: 'corrupt reaction dead letter'),
        reactionId: safeReactionId,
        attempts: safeAttempts,
      );
    } on Object catch (error, stackTrace) {
      return ZfaReactionDeadLetterEntry(
        entryId: record.recordId,
        intentName: name,
        intent: null,
        failure: AppFailure.from(error, stackTrace),
        reactionId: safeReactionId,
        attempts: safeAttempts,
      );
    }
  }
}
