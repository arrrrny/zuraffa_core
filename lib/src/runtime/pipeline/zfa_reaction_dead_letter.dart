import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// Encodes a reaction intent to and from the wire form a dead letter persists
/// (zuraffa_core#241).
///
/// A reaction intent is an arbitrary `Object?`, so the dead letter cannot
/// serialize it on its own: the caller that owns the intent types supplies the
/// codec. [intentName] is the stable key a replay registry is looked up by, and
/// [encode] / [decode] must round-trip.
abstract interface class ZfaReactionIntentCodec {
  /// The stable name of [intent]'s type, e.g. `RefreshListingsIntent`.
  String intentName(Object? intent);

  /// Encodes [intent] into its persisted wire map.
  Map<String, Object?> encode(Object? intent);

  /// Rebuilds an intent from [wire], given its [intentName].
  Object? decode(String intentName, Map<String, Object?> wire);
}

/// One reaction hop that failed for good, recorded for replay after a restart
/// (zuraffa_core#241).
///
/// [entryId] is assigned by the store that wrote the entry (empty before the
/// write); [intentName] is the codec's name for [intent], and [failure] is why
/// the hop was not retried further. [attempts] counts every dispatch the hop
/// made, retries included.
@immutable
final class ZfaReactionDeadLetterEntry {
  const ZfaReactionDeadLetterEntry({
    this.entryId = '',
    required this.intentName,
    required this.intent,
    required this.failure,
    this.reactionId,
    this.attempts = 1,
  });

  /// The storage key the entry was written under, or `''` before a write.
  final String entryId;

  /// The codec name of [intent]'s type.
  final String intentName;

  /// The intent whose hop failed for good.
  final Object? intent;

  /// Why the hop was not retried further.
  final AppFailure failure;

  /// The reaction that resolved [intent], or `null` for the root dispatch.
  final String? reactionId;

  /// Every dispatch the hop made, retries included.
  final int attempts;
}

/// The dead-letter port: the durable home of a reaction hop that failed for
/// good (zuraffa_core#241).
///
/// A hop is written once when it is not retried further, and removed once a
/// replay succeeds. Removal follows the replay, so a crash in between replays
/// the hop again: recovery is at-least-once, and a runner must be idempotent on
/// the entry it replays.
abstract interface class ZfaReactionDeadLetter {
  /// Writes [entry] and answers its storage id.
  Future<String> write(ZfaReactionDeadLetterEntry entry);

  /// Every entry still waiting to be replayed, oldest first.
  ///
  /// The whole queue is materialized and decoded: a caller that needs only a
  /// prefix still pays for every entry, so a very large queue is a cost a
  /// bounded implementation would have to add to this port.
  Future<List<ZfaReactionDeadLetterEntry>> readAll();

  /// Removes the entry stored under [entryId] (a replay succeeded).
  Future<void> remove(String entryId);
}

/// In-memory [ZfaReactionDeadLetter] for proofs and tests.
final class InMemoryReactionDeadLetter implements ZfaReactionDeadLetter {
  final List<ZfaReactionDeadLetterEntry> _entries =
      <ZfaReactionDeadLetterEntry>[];
  int _sequence = 0;

  @override
  Future<String> write(ZfaReactionDeadLetterEntry entry) async {
    final entryId = 'dead-letter-${_sequence++}';
    _entries.add(
      ZfaReactionDeadLetterEntry(
        entryId: entryId,
        intentName: entry.intentName,
        intent: entry.intent,
        failure: entry.failure,
        reactionId: entry.reactionId,
        attempts: entry.attempts,
      ),
    );
    return entryId;
  }

  @override
  Future<List<ZfaReactionDeadLetterEntry>> readAll() async =>
      List<ZfaReactionDeadLetterEntry>.unmodifiable(_entries);

  @override
  Future<void> remove(String entryId) async {
    _entries.removeWhere((entry) => entry.entryId == entryId);
  }
}
