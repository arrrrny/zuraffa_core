import 'package:meta/meta.dart';

/// An isolated namespace for durable state: one browser profile, one account,
/// one tenant (issue #345).
///
/// A scope is a path of `/`-separated segments with [root] as the empty
/// namespace. It is a value: two scopes with the same path are equal, so a
/// storage that partitions on it never grows two partitions for one profile.
///
/// The namespace contract is [ZfaProfileScoped]: a durable seam answers the
/// scope it is bound to and can hand out an isolated handle for another one,
/// sharing the same backend. Isolation is by partition (a store per scope, a
/// key prefix in a storage), never by filtering one shared list, so a handle
/// for profile `a` cannot read profile `b`'s records at all.
@immutable
final class ZfaProfileScope {
  const ZfaProfileScope._(this.id);

  /// The default, un-namespaced scope.
  static const ZfaProfileScope root = ZfaProfileScope._('');

  /// The scope named by [id], a `/`-separated path of non-empty segments.
  factory ZfaProfileScope.named(String id) {
    if (id.isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'must not be empty: ZfaProfileScope.root is the un-namespaced scope',
      );
    }
    for (final segment in id.split(_separator)) {
      if (segment.isEmpty) {
        throw ArgumentError.value(
          id,
          'id',
          'must not contain an empty segment',
        );
      }
    }
    return ZfaProfileScope._(id);
  }

  static const String _separator = '/';

  /// The scope's path, `''` for [root].
  final String id;

  /// Whether this is [root], the un-namespaced scope.
  bool get isRoot => id.isEmpty;

  /// The scope nested one segment under this one.
  ZfaProfileScope child(String segment) {
    if (segment.isEmpty || segment.contains(_separator)) {
      throw ArgumentError.value(
        segment,
        'segment',
        'must be one non-empty path segment',
      );
    }
    return ZfaProfileScope._(isRoot ? segment : '$id$_separator$segment');
  }

  /// [key] qualified into this namespace.
  ///
  /// A root scope qualifies nothing, so a storage built before profiles
  /// existed keeps its exact keys.
  String qualify(String key) => isRoot ? key : '$id$_separator$key';

  @override
  bool operator ==(Object other) => other is ZfaProfileScope && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => isRoot ? 'ZfaProfileScope.root' : 'ZfaProfileScope($id)';
}

/// A durable seam that can be partitioned into isolated profile namespaces
/// (issue #345).
///
/// Implemented by the kernel's store and by its in-memory reference storage
/// implementations. A backend outside the kernel opts in by implementing it;
/// consumers written against [ZfaProfileScoped] then partition it without
/// knowing the concrete type.
abstract interface class ZfaProfileScoped<S> {
  /// The namespace this handle is bound to.
  ZfaProfileScope get profileScope;

  /// An isolated handle over [scope]'s state, sharing this handle's backend.
  ///
  /// Asking for the current scope answers this handle; asking for another one
  /// answers (and caches) the handle for that namespace. A record written
  /// through one scope is invisible through another.
  S forProfile(ZfaProfileScope scope);
}

/// [seam] as a [ZfaProfileScoped] of [S], or `null` when it does not opt into
/// profiles.
///
/// A [ZfaProfileScoped] is found through a runtime type test only: a storage
/// interface and its profile capability are unrelated types, so there is no
/// static relationship to rely on.
ZfaProfileScoped<S>? zfaProfiled<S>(Object seam) =>
    seam is ZfaProfileScoped<S> ? seam : null;
