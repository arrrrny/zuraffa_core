part of 'zfa_store.dart';

/// One staged write inside a [ZfaStoreBatch].
final class _ZfaStoreOperation {
  _ZfaStoreOperation.upsert(
    this.descriptor,
    this.key,
    this.entity,
    this.indexesResolver,
  ) : kind = ZfaStoreMutationKind.upsert,
      patch = null;

  _ZfaStoreOperation.patch(
    this.descriptor,
    this.key,
    this.patch,
    this.entity,
    this.indexesResolver,
  ) : kind = ZfaStoreMutationKind.patch;

  _ZfaStoreOperation.delete(this.descriptor, this.key, this.indexesResolver)
    : kind = ZfaStoreMutationKind.delete,
      patch = null,
      entity = null;

  final ZfaStoreMutationKind kind;
  final ZorphyEntityDescriptor descriptor;
  final Object key;
  final ZorphyPatch<ZorphyEntityBase<Object?>>? patch;
  final ZorphyEntityBase<Object?>? entity;

  /// Resolves the index handles this write maintains, at COMMIT time.
  ///
  /// The resolver is captured where the entity type is still CONCRETE (the
  /// staging method's [T]); [_apply] holds only the base descriptor — a batch
  /// stages operations without its own type parameter — and building handles
  /// from it would widen the index's field accessors to
  /// `ZorphyEntityBase<Object?>`, a covariant read the runtime rejects. Invoking
  /// the resolver at apply time re-reads the handles after any index rebuild
  /// (a descriptor hot-swap) that happened between staging and the commit, so
  /// a write never lands on handles the bucket has since replaced.
  final List<_MaintainedIndex> Function() indexesResolver;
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

/// One committed write, identified by key only.
///
/// The entry of the [ZfaStore.onCommit] feed: [typeName] and [principalKey]
/// name the entity the write addressed and [kind] says what it did. No entity
/// instance crosses that feed, so a reaction can key off a commit without
/// holding the committed data alive.
final class ZfaStoreKeyRef {
  /// Creates one committed-write reference.
  const ZfaStoreKeyRef({
    required this.kind,
    required this.typeName,
    required this.principalKey,
  });

  /// What the write did.
  final ZfaStoreMutationKind kind;

  /// The `typeName` of the entity's descriptor.
  final String typeName;

  /// The principal key the write addressed.
  final Object principalKey;
}

/// The key-only report of one committed change, delivered by
/// [ZfaStore.onCommit].
///
/// One report is one committed unit: a single [ZfaStore.upsert] /
/// [ZfaStore.patch] / [ZfaStore.delete], or one committed [ZfaStore.batch], so
/// a batch touching N keys is ONE report carrying N [keys]. Listeners run
/// after every scoped revision tick of the change has landed (the S8
/// drain-once boundary), never mid-batch.
final class ZfaStoreCommit {
  /// Creates the report for one committed change.
  ///
  /// [keys] is copied into an unmodifiable list, so neither the caller's list
  /// nor a reader of [keys] can mutate the report.
  ZfaStoreCommit({required this.revision, required List<ZfaStoreKeyRef> keys})
    : keys = List<ZfaStoreKeyRef>.unmodifiable(keys);

  /// The store-wide revision the change produced.
  final int revision;

  /// Every write the change committed, in applied order. Unmodifiable.
  final List<ZfaStoreKeyRef> keys;
}
