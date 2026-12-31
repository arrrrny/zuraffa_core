import 'package:meta/meta.dart';

/// A typed service identity (zuraffa_core#346).
///
/// Registration and resolution are keyed by this token, never by a runtime
/// type lookup: no mirrors, no `dynamic` cast at the boundary. Two keys are the
/// same service only when both the name and the value type [T] agree, so a
/// `ZfaServiceKey<int>('cache')` can never resolve the `String` registered under
/// the same name.
@immutable
final class ZfaServiceKey<T> {
  /// Creates the key for the service named [name].
  const ZfaServiceKey(this.name);

  /// The service's name within its registry.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ZfaServiceKey<T> &&
      other.runtimeType == runtimeType &&
      other.name == name;

  @override
  int get hashCode => Object.hash(runtimeType, name);

  @override
  String toString() => 'ZfaServiceKey<$T>($name)';
}

/// The typed, reflection-free service locator contract (zuraffa_core#346).
///
/// It is the kernel contract `zuraffa`'s `ZfaContainer` implements: an app
/// registers its domain services, repositories and profile-scoped values under
/// [ZfaServiceKey]s and resolves them without `get_it`, `provider` or mirrors
/// (ZFA016). [child] opens a nested scope for a profile or a feature: it sees
/// everything its parent registered, may shadow any of it, and its own
/// registrations disappear when it is disposed.
///
/// A registration is either an instance ([register]) or a lazy factory
/// ([registerLazy]) created on first resolve and cached in the scope that
/// declared it, so a child resolving a parent's lazy service shares the
/// parent's one instance.
abstract interface class ZfaServiceRegistry {
  /// Registers [service] under [key], replacing whatever this scope held for it.
  void register<T>(ZfaServiceKey<T> key, T service);

  /// Registers a factory that [create]s the service on first resolve.
  ///
  /// The factory receives the declaring scope — the scope that registered the
  /// lazy — so it can resolve its own dependencies from there. The created
  /// service is cached in that scope: later resolves answer the same instance.
  void registerLazy<T>(
    ZfaServiceKey<T> key,
    T Function(ZfaServiceRegistry scope) create,
  );

  /// Whether [key] resolves in this scope or one of its ancestors.
  bool isRegistered<T>(ZfaServiceKey<T> key);

  /// Resolves [key], or `null` when neither this scope nor an ancestor holds it.
  T? maybeResolve<T>(ZfaServiceKey<T> key);

  /// Resolves [key], throwing a [StateError] that names the fix when absent.
  T resolve<T>(ZfaServiceKey<T> key);

  /// Opens a nested scope that inherits this one.
  ZfaServiceRegistry child();

  /// Releases this scope's registrations; an ancestor's stay resolvable.
  ///
  /// It is idempotent, and registering into a disposed scope throws.
  void dispose();
}

/// The kernel's [ZfaServiceRegistry]: one entry table over an optional parent
/// scope (zuraffa_core#346).
///
/// A root scope has no parent; every [child] links to the scope it was opened
/// from. Resolution walks the chain from the nearest scope outward, so a
/// child's registration shadows its parent's while everything else stays
/// visible. The table is per scope, which is what makes a profile scope's
/// teardown ([dispose]) independent of the root's.
final class ZfaServiceScope implements ZfaServiceRegistry {
  /// Opens a root scope.
  ZfaServiceScope() : this._(null);

  ZfaServiceScope._(this._parent);

  final ZfaServiceRegistry? _parent;
  final Map<ZfaServiceKey<Object?>, Object?> _entries =
      <ZfaServiceKey<Object?>, Object?>{};

  /// The lazy keys currently being created, so a factory that resolves its own
  /// key (directly or through another lazy service) fails with a named error
  /// instead of recursing until the stack overflows.
  final Set<ZfaServiceKey<Object?>> _resolving = <ZfaServiceKey<Object?>>{};

  bool _disposed = false;

  @override
  void register<T>(ZfaServiceKey<T> key, T service) {
    _ensureOpen();
    _entries[key] = service;
  }

  @override
  void registerLazy<T>(
    ZfaServiceKey<T> key,
    T Function(ZfaServiceRegistry scope) create,
  ) {
    _ensureOpen();
    _entries[key] = _LazyService((scope) => create(scope));
  }

  @override
  bool isRegistered<T>(ZfaServiceKey<T> key) =>
      _entries.containsKey(key) || (_parent?.isRegistered<T>(key) ?? false);

  @override
  T? maybeResolve<T>(ZfaServiceKey<T> key) {
    if (_entries.containsKey(key)) {
      final entry = _entries[key];
      if (entry is _LazyService) {
        if (!_resolving.add(key)) {
          throw StateError(
            'Cyclic lazy service registration for $key '
            '--> fix: break the cycle by registering one of the services '
            'directly (register(key, service)).',
          );
        }
        try {
          final created = entry.create(this) as T;
          // A lazy factory that disposes its scope mid-creation must not
          // resurrect the key into the disposed table (zuraffa_core#693).
          if (!_disposed) _entries[key] = created;
          return created;
        } finally {
          _resolving.remove(key);
        }
      }
      return entry as T;
    }
    return _parent?.maybeResolve<T>(key);
  }

  @override
  T resolve<T>(ZfaServiceKey<T> key) {
    final resolved = maybeResolve<T>(key);
    if (resolved == null && !isRegistered<T>(key)) {
      throw StateError(
        'No service registered for $key '
        '--> fix: register it on this scope or an ancestor '
        '(register(key, service) / registerLazy(key, factory)).',
      );
    }
    return resolved as T;
  }

  @override
  ZfaServiceRegistry child() {
    // A child of a disposed scope is refused before it can inherit a dead
    // table (zuraffa_core#693).
    _ensureOpen();
    return ZfaServiceScope._(this);
  }

  @override
  void dispose() {
    _entries.clear();
    _disposed = true;
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError(
        'This ZfaServiceScope is disposed '
        '--> fix: resolve through its parent or open a new child scope.',
      );
    }
  }
}

/// A not-yet-created service in a [ZfaServiceScope]'s table.
final class _LazyService {
  _LazyService(this.create);

  final Object? Function(ZfaServiceRegistry scope) create;
}
