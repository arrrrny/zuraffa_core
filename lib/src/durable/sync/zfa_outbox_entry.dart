import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_outbox_entry.zorphy.dart';

/// One durable outbox entry: a queued, unsynced entity patch (ZFC-013, issue
/// #77).
///
/// While a replica is offline every local edit is journaled as an outbox entry
/// keyed by the entity's [entityType] / [entityKey]; [patch] is the patch's
/// JSON wire form and [sequence] is the monotonically increasing position the
/// outbox assigned at enqueue, so a reconnect flushes the entries in the SAME
/// order on every host.
///
/// This is a zorphy archetype (ZFA010): the `$ZfaOutboxEntry` spec carries the
/// fields and zorphy generates the concrete `ZfaOutboxEntry` with its wire
/// codec, `copyWith`, value equality and boundary validation.
@ZorphyValue()
@immutable
abstract class $ZfaOutboxEntry {
  /// The stable, unique id of this entry.
  final String entryId;

  /// The entity type the patch applies to.
  final String entityType;

  /// The entity's principal key the patch applies to.
  final String entityKey;

  /// The patch's JSON wire form.
  final String patch;

  /// The monotonically increasing position assigned at enqueue.
  final int sequence;

  /// Creates an outbox entry [entryId] for [entityType] / [entityKey] carrying
  /// [patch] at [sequence].
  const $ZfaOutboxEntry({
    required this.entryId,
    required this.entityType,
    required this.entityKey,
    required this.patch,
    required this.sequence,
  });
}
