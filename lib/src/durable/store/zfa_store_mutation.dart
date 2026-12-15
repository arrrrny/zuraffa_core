part of 'zfa_store.dart';

/// One staged write inside a [ZfaStoreBatch].
final class _ZfaStoreOperation {
  const _ZfaStoreOperation.upsert(
    this.descriptor,
    this.key,
    this.entity,
    this.indexes,
  ) : kind = ZfaStoreMutationKind.upsert,
      patch = null;

  const _ZfaStoreOperation.patch(
    this.descriptor,
    this.key,
    this.patch,
    this.entity,
    this.indexes,
  ) : kind = ZfaStoreMutationKind.patch;

  const _ZfaStoreOperation.delete(this.descriptor, this.key, this.indexes)
    : kind = ZfaStoreMutationKind.delete,
      patch = null,
      entity = null;

  final ZfaStoreMutationKind kind;
  final ZorphyEntityDescriptor descriptor;
  final Object key;
  final ZorphyPatch<ZorphyEntityBase<Object?>>? patch;
  final ZorphyEntityBase<Object?>? entity;

  /// The index handles this write maintains, resolved where the entity type is
  /// still CONCRETE.
  ///
  /// [_apply] holds only the base descriptor (a batch stages operations without
  /// its own type parameter), and building handles from it would widen the
  /// index's field accessors to `ZorphyEntityBase<Object?>` — a covariant read the
  /// runtime rejects.
  final List<_MaintainedIndex> indexes;
}

/// The kind of write a [ZfaStoreMutationEntry] records.
enum ZfaStoreMutationKind {
  /// An insert or replace.
  upsert,

  /// A patch application.
  patch,

  /// A removal.
  delete,
}

/// One write a [ZfaStoreMutation] applied.
///
/// The list is the persistable unit a store adapter flushes: [kind] says what
/// happened, [typeName] resolves the descriptor, [key] is the principal key the
/// caller addressed, and [entity] is the resulting entity (the inserted one,
/// the patched one, or `null` for a delete).
final class ZfaStoreMutationEntry {
  /// Creates one applied-write entry.
  const ZfaStoreMutationEntry({
    required this.kind,
    required this.typeName,
    required this.key,
    this.entity,
  });

  /// What the write did.
  final ZfaStoreMutationKind kind;

  /// The `typeName` of the entity's descriptor.
  final String typeName;

  /// The principal key the write addressed.
  final Object key;

  /// The entity after the write, or `null` for a delete.
  final ZorphyEntityBase<Object?>? entity;
}

/// What a [ZfaStore.batch] changed — the report a caller can assert on.
final class ZfaStoreMutation {
  /// Creates the report for a settled batch.
  ///
  /// [entries] is copied into an unmodifiable list, so neither the caller's
  /// list nor a reader of [entries] can mutate the report.
  ZfaStoreMutation({
    required this.revision,
    required List<ZfaStoreMutationEntry> entries,
    required this.touchedTypes,
    required this.touchedKeys,
  }) : entries = List<ZfaStoreMutationEntry>.unmodifiable(entries);

  /// The store-wide revision after the batch (unchanged from before it when
  /// nothing was applied).
  final int revision;

  /// Every write the batch applied, in staged order. Unmodifiable.
  final List<ZfaStoreMutationEntry> entries;

  /// How many distinct `typeName`s the batch touched — each notified once,
  /// however many buckets (descriptors) of that type the batch wrote.
  final int touchedTypes;

  /// How many keys the batch touched — each notified once, however many writes
  /// landed on it.
  final int touchedKeys;

  /// How many writes the batch applied: every staged [ZfaStoreBatch.upsert],
  /// plus the [ZfaStoreBatch.patch] and [ZfaStoreBatch.delete] calls that hit.
  int get applied => entries.length;
}
