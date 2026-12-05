import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_idempotency_record.zorphy.dart';

/// One durable idempotency record: the dedupe unit a boundary writes before it
/// runs a side-effecting command (ZFC-007, issue #77).
///
/// [key] is the caller's idempotency key; [fingerprint] is the canonical digest
/// of the command's meaning, so a replay with the same key but a different
/// fingerprint is refused rather than silently deduped. [result] is the
/// JSON-encoded result of the first run (absent until [committed]); [committed]
/// marks whether the command's effect is durable.
///
/// This is a zorphy archetype (ZFA010): the `$ZfaIdempotencyRecord` spec
/// carries the fields and zorphy generates the concrete
/// `ZfaIdempotencyRecord` with its wire codec, `copyWith`, value equality and
/// boundary validation.
@ZorphyValue()
@immutable
abstract class $ZfaIdempotencyRecord {
  /// The caller's idempotency key.
  final String key;

  /// The canonical digest of the command's meaning (ZFC-007).
  final String fingerprint;

  /// The JSON-encoded result of the first run, absent until committed.
  final String? result;

  /// Whether the command's effect is durable.
  final bool committed;

  /// Creates an idempotency record for [key] / [fingerprint] carrying [result]
  /// and [committed] state.
  const $ZfaIdempotencyRecord({
    required this.key,
    required this.fingerprint,
    this.result,
    required this.committed,
  });
}
