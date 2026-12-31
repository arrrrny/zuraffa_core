part of 'zfa_store.dart';

/// The lifecycle and profile-scope operations of a [ZfaStore].
///
/// A store handle is one node of a shared profile cache: [forProfile] mints (or
/// reuses) one isolated store per namespace, [closeProfile] releases one, and
/// [dispose] tears a handle down. The root handle owns the cache; a profile
/// handle owns only its own reactive island, so disposing it cannot tear down
/// its siblings.
final class _StoreLifecycle {
  _StoreLifecycle(this._store);

  final ZfaStore _store;

  /// The isolated store for [scope], cached per scope (issue #345).
  ZfaStore forProfile(ZfaProfileScope scope) {
    _store._ensureOpen();
    if (scope == _store._profileScope) return _store;
    final existing = _store._profiles[scope];
    if (existing != null) return existing;
    // The constructor registers the new handle in the shared cache. A fresh
    // owner per profile: the closed handle is then the island's only strong
    // holder, so dropping it lets the signals be collected instead of growing
    // the root island on every open/close cycle.
    return ZfaStore._(
      _store._registry,
      Object(),
      scope,
      _store._profiles,
      false,
      _store._revisions.telemetry,
      _store._revisions.telemetryClock,
    );
  }

  /// Releases the store cached for [scope] (issue #345).
  ///
  /// The root must be open, and [ZfaProfileScope.root] is released by
  /// [dispose], never here — closing it would tear the shared cache down
  /// behind every handle. Closing an unknown named scope is a no-op.
  void closeProfile(ZfaProfileScope scope) {
    _store._ensureOpen();
    if (scope == ZfaProfileScope.root) {
      throw ArgumentError.value(
        scope,
        'scope',
        'ZfaProfileScope.root is the root store; release it with dispose()',
      );
    }
    _store._profiles.remove(scope)?.dispose();
  }

  /// The dispose path: tears down the profiles a root owns, drops the rows and
  /// index handles, and publishes the emptied store one last time.
  void dispose() {
    if (_store._disposed) return;
    _store._disposed = true;
    if (_store._isRoot) {
      for (final profile in _store._profiles.values.toList(growable: false)) {
        profile.dispose();
      }
      _store._profiles.clear();
    } else if (identical(_store._profiles[_store._profileScope], _store)) {
      // A profile disposing itself must not leave a dead handle in the shared
      // cache: the next forProfile(scope) would answer the disposed handle and
      // every mutation on it would throw. Only the root owns the cache, so a
      // profile removes its own registration; the identity check keeps a stale
      // handle from evicting a newer one.
      _store._profiles.remove(_store._profileScope);
    }
    _store._indexes.data.clear();
    _store._indexes.clearMaintained();
    _store._revisions.publishAndClear();
  }
}
