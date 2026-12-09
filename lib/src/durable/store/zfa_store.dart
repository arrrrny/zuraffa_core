import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/signals/zfa_signals.dart';
import 'zfa_document.dart';
import 'zfa_query.dart';
import 'zfa_type_registry.dart';

/// A reactive, normalized entity store (ZFC-008).
///
/// The store holds entities of many types, each keyed by its principal key and
/// bucketed by [ZorphyEntityDescriptor.typeName] — *normalized*, so an entity
/// is stored exactly once and every reference resolves through its key. All
/// reflection-free: the store never inspects a runtime type, it resolves keys,
/// diffs, patches and wire codecs purely through the registered
/// [ZorphyEntityDescriptor] (AGENTS.md rule 1 — zero `dart:mirrors`).
///
/// ## Reactivity
///
/// Every mutation bumps an owner-keyed [ZfaSignal] revision. A [ZfaDocument] or
/// [ZfaQuery] read through [read] / [readAll] inside a [ZfaComputed] or
/// [ZfaEffect] subscribes that node to the revision, so it recomputes exactly
/// when the store changes — the same owner-keyed reactive graph the signals
/// layer (ZFC-004) defines, with the store as one more dependency.
///
/// The store is the single owner of its reactive island: pass [owner] to keep
/// the store and every document/query derived from it on one GC root, or let it
/// mint a private one.
final class ZfaStore {
  /// Creates a store over [registry], scoping its reactive island to [owner]
  /// (a private owner is minted when none is given).
  ZfaStore({required ZfaTypeRegistry registry, Object? owner})
    : this._(registry, owner ?? Object());

  ZfaStore._(this._registry, this._owner)
    : _revision = ZfaSignal<int>(_owner, 0);

  final ZfaTypeRegistry _registry;
  final Object _owner;
  final ZfaSignal<int> _revision;

  /// Detachable subscriptions to [revision], registered through [onChange].
  ///
  /// A separate list, not the signal graph: a [ZfaEffect] re-runs on change but
  /// has no detach, so a cancelled watch would stay subscribed forever.
  final List<void Function()> _changeListeners = <void Function()>[];

  /// Buckets are keyed by `(typeName, principal-key field name)`, not by
  /// [ZorphyEntityDescriptor.typeName] alone.
  ///
  /// Two descriptors can share a `typeName` (registration is last-write-wins)
  /// while declaring *different* principal-key fields. Bucketing by `typeName`
  /// alone would let their entities collide on the same key — one entity
  /// silently overwriting the other, and `read`/`patch`/`delete` resolving the
  /// wrong record. The principal-key field name is part of the bucket identity
  /// so each descriptor's entities live in their own space (ZFC-008).
  final Map<(String, String), Map<Object, Object>> _data =
      <(String, String), Map<Object, Object>>{};

  /// The registry this store resolves descriptors through.
  ZfaTypeRegistry get registry => _registry;

  /// A monotonically increasing change counter, bumped by every mutation.
  ///
  /// Reactive nodes subscribe to this counter (via [read] / [readAll]); it is
  /// exposed so a host can key derived caches off it or assert a mutation
  /// happened without diffing the whole store.
  int get revision => _revision.value;

  /// Registers [listener] to run after every mutation that bumps [revision],
  /// returning a function that removes it again.
  ///
  /// The detachable subscription a live view needs ([ZfaStoreAdapter.watch]): a
  /// [ZfaEffect] re-runs on change but cannot be detached, so a cancelled watch
  /// would stay subscribed to the store forever. The remover is idempotent.
  /// Listeners run in registration order after the mutation's signal
  /// notifications, and the list is snapshotted per mutation, so a listener may
  /// add or remove listeners (itself included) without disturbing the current
  /// dispatch. A listener that throws is reported to the current zone and does
  /// not abort the remaining listeners: the mutation it observed has already
  /// been applied, so escaping from the mutating call would report a failure
  /// that did not happen.
  void Function() onChange(void Function() listener) {
    _changeListeners.add(listener);
    return () {
      _changeListeners.remove(listener);
    };
  }

  /// Inserts or replaces [entity], keyed by its principal key, and notifies
  /// subscribers.
  void upsert<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  ) {
    final key = descriptor.principalKeyOf(entity);
    final bucket = _data.putIfAbsent(
      _bucketKeyFor(descriptor),
      () => <Object, Object>{},
    );
    bucket[key] = entity;
    _bump();
  }

  /// Reads the entity stored under [key] for [descriptor]'s type.
  ///
  /// Inside a [ZfaComputed] / [ZfaEffect] the read subscribes the node to the
  /// store's revision, so the node recomputes on the next mutation.
  T? read<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    _revision.value;
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    return bucket[key] as T?;
  }

  /// Reads every entity of [descriptor]'s type as a growable list.
  ///
  /// Subscribes the reading node to the store's revision, as [read] does.
  List<T> readAll<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) {
    _revision.value;
    final typeName = descriptor.typeName;
    final out = <T>[];
    for (final entry in _data.entries) {
      if (entry.key.$1 != typeName) continue;
      out.addAll(entry.value.values.whereType<T>());
    }
    return out;
  }

  /// Applies [patch] to the entity stored under [key] and returns the result,
  /// or `null` when the type bucket or key is absent.
  T? patch<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return null;
    final current = bucket[key] as T?;
    if (current == null) return null;
    final next = descriptor.applyPatch(current, patch);
    bucket[key] = next;
    _bump();
    return next;
  }

  /// Removes the entity stored under [key] and reports whether one was
  /// removed.
  bool delete<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) {
    final bucket = _data[_bucketKeyFor(descriptor)];
    if (bucket == null) return false;
    final removed = bucket.remove(key);
    if (removed == null) return false;
    _bump();
    return true;
  }

  /// A typed query over [descriptor]'s type.
  ZfaQuery<T> query<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
  ) => ZfaQuery<T>(this, descriptor);

  /// Decodes a persisted wire [raw] map into a [T] through [descriptor]'s
  /// schema-migration seam (issue #44).
  ///
  /// When the payload's persisted `schemaVersion` is behind
  /// [ZorphyEntityDescriptor.schemaVersion] and the descriptor carries a
  /// [ZorphyEntityDescriptor.migrateWire] upcaster, [raw] is upgraded first.
  /// The upgraded map is stamped with the current `schemaVersion` before
  /// [ZorphyEntityDescriptor.fromWire] runs, so the boundary decodes it
  /// directly instead of migrating a second time — a second pass would read
  /// the already-migrated fields as absent and drop them.
  ///
  /// A boundary failure is converted to a typed [AppFailure] carrying the
  /// field violations; a raw [TypeError]/[CastError] never crosses this seam
  /// (AGENTS.md rule 4).
  Result<T, AppFailure> decode<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Map<String, Object?> raw,
  ) {
    final current = descriptor.schemaVersion;
    final rawVersion = raw['schemaVersion'];
    // A non-int `schemaVersion` is treated as v1 here; the generated fromWire
    // still raises a field violation for it, so decode surfaces a typed
    // AppFailure rather than passing garbage silently.
    final fromVersion = rawVersion is int ? rawVersion : 1;
    final migrate = descriptor.migrateWire;
    var effective = raw;
    if (migrate != null && fromVersion < current) {
      try {
        effective = <String, Object?>{
          ...migrate(raw, fromVersion),
          'schemaVersion': current,
        };
      } on Object catch (error) {
        return Result<T, AppFailure>.err(
          AppFailure.boundaryViolation(
            message:
                'decode failed for ${descriptor.typeName}: '
                'migrateWire threw $error',
            violations: <FieldViolation>[],
          ),
        );
      }
    }
    return descriptor
        .fromWire(effective)
        .fold(
          (value) => Result<T, AppFailure>.ok(value),
          (error) => Result<T, AppFailure>.err(
            AppFailure.boundaryViolation(
              message: 'decode failed for ${descriptor.typeName}',
              violations: error.violations,
            ),
          ),
        );
  }

  /// A reactive handle to the single entity stored under [key].
  ZfaDocument<T> document<T extends ZorphyEntityBase>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  ) => ZfaDocument<T>(this, descriptor, key, _owner);

  /// The bucket identity for [descriptor]: its `typeName` paired with the name
  /// of its principal-key field, so two descriptors that share a `typeName` but
  /// key on different fields never collide (see [_data]).
  (String, String) _bucketKeyFor(ZorphyEntityDescriptor descriptor) =>
      (descriptor.typeName, descriptor.principalKeyField.name);

  void _bump() {
    _revision.value = _revision.value + 1;
    for (final listener in List<void Function()>.of(_changeListeners)) {
      try {
        listener();
      } on Object catch (error, stackTrace) {
        // Isolate the failure per listener: one throwing subscriber must not
        // starve the rest of the dispatch, and the mutation has already
        // applied, so the error is reported to the zone instead of escaping.
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }
}
