import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/signals/zfa_signals.dart';
import 'zfa_principal_key.dart';
import 'zfa_store_access.dart';
import 'zfa_watch.dart';

/// A reactive handle to one entity inside a [ZfaStore] (ZFC-008).
///
/// A document is the single-entity view of the normalized store: it reads the
/// entity stored under [key] through a [ZfaComputed], so [value] recomputes
/// exactly when *that key* changes (the computed subscribes to the key's
/// revision via [ZfaStore.readScoped]) — a patch to a sibling entity of the same
/// type, or to another type, does not recompute it. Writes go back through the
/// store, keyed by the descriptor — the document never mutates the entity in
/// place.
///
/// [signal] is the push-style view of the same key ([ZfaStore.watchDocument])
/// for hosts that subscribe rather than poll, and it is minted once per
/// document — [ZfaWatch.dispose] releases it when the document's host is done
/// with it.
///
/// [T] is the entity type; the [descriptor] is the reflection-free seam that
/// resolves the principal key, diff and patch, so a document is valid under AOT
/// with no `dart:mirrors`.
final class ZfaDocument<T extends ZorphyEntityBase<Object?>> {
  /// Creates a document over [key] in [store], scoped to [owner]'s reactive
  /// island.
  ZfaDocument(
    ZfaStoreAccess store,
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    Object owner,
  ) : _store = store,
      _descriptor = descriptor,
      _key = key,
      _value = ZfaComputed<T?>(
        owner,
        () => store.readScoped<T>(descriptor, key),
      );

  final ZfaStoreAccess _store;
  final ZorphyEntityDescriptor<T> _descriptor;
  final Object _key;
  final ZfaComputed<T?> _value;
  ZfaWatch<T?>? _signal;

  /// The principal key this document addresses.
  Object get key => _key;

  /// The current entity, or `null` when nothing is stored under [key].
  T? get value => _value.value;

  /// Whether an entity is currently stored under [key].
  bool get exists {
    final v = _value.value;
    return v != null;
  }

  /// A key-scoped, cancellable view of this document, minted on first read.
  ///
  /// Its `value` is [value] pushed rather than polled: it changes exactly when
  /// [key] changes, and [ZfaWatch.dispose] releases the effect behind it.
  ZfaWatch<T?> get signal =>
      _signal ??= _store.watchDocument<T>(_descriptor, _key);

  /// Inserts or replaces the entity under [key] with [next], which must keep
  /// [key] as its principal key. An [next] keyed elsewhere throws a typed
  /// [AppFailure] (code 'store.patch.key') instead of silently writing a
  /// second entity under its own key.
  void update(T next) {
    // Principal-key immutability, keyed through the descriptor's canonical
    // digest so two equal composite keys still address the same document.
    if (zfaPrincipalKeyDigest(_descriptor, _key) !=
        zfaPrincipalKeyDigest(
          _descriptor,
          _descriptor.zfaPrincipalKeyOf(next),
        )) {
      throw AppFailure.boundaryViolation(
        message:
            'updating the document for "$_key" with an entity keyed '
            '"${_descriptor.zfaPrincipalKeyOf(next)}"; the principal key '
            'is immutable',
        violations: const <FieldViolation>[],
        code: 'store.patch.key',
      );
    }
    _store.upsert<T>(_descriptor, next);
  }

  /// Applies [patch] to the stored entity, when one exists.
  void patch(ZorphyPatch<T> patch) => _store.patch<T>(_descriptor, _key, patch);

  /// Removes the stored entity, when one exists.
  void delete() => _store.delete<T>(_descriptor, _key);
}
