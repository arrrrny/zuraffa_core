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
  ///
  /// A segment is an opaque name, never a path element: `.` and `..` are
  /// refused, so a host that maps a scope id onto a filesystem path cannot be
  /// walked out of its root.
  factory ZfaProfileScope.named(String id) {
    if (id.isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'must not be empty: ZfaProfileScope.root is the un-namespaced scope',
      );
    }
    for (final segment in id.split(_separator)) {
      _checkSegment(segment, 'id');
    }
    return ZfaProfileScope._(id);
  }

  static const String _separator = '/';

  static void _checkSegment(String segment, String name) {
    if (segment.isEmpty) {
      throw ArgumentError.value(segment, name, 'must not be an empty segment');
    }
    if (segment == '.' || segment == '..') {
      throw ArgumentError.value(
        segment,
        name,
        'must be an opaque name, not a relative path element',
      );
    }
    // A segment is an opaque name, never a path element a host might map onto
    // a filesystem or a URL: refuse the separator escape `\`, the drive/URL
    // colon `:`, NUL, every ASCII control character (< 0x20 or 0x7f) and a
    // whitespace-only name, so no scope id can be read differently by one
    // parser than another (issue #675).
    // 0x5C `\`, 0x3A `:`, 0x00-0x1F and 0x7F: the separator escape, the
    // drive/URL colon, the control characters (NUL included) and DEL.
    for (final code in segment.codeUnits) {
      if (code == 0x5C || code == 0x3A || code < 0x20 || code == 0x7F) {
        throw ArgumentError.value(
          segment,
          name,
          'must not contain a backslash, colon, NUL or control character',
        );
      }
    }
    if (segment.trim().isEmpty) {
      throw ArgumentError.value(segment, name, 'must not be whitespace-only');
    }
  }

  /// The scope's path, `''` for [root].
  final String id;

  /// Whether this is [root], the un-namespaced scope.
  bool get isRoot => id.isEmpty;

  /// The scope nested one segment under this one.
  ZfaProfileScope child(String segment) {
    if (segment.contains(_separator)) {
      throw ArgumentError.value(
        segment,
        'segment',
        'must be one non-empty path segment',
      );
    }
    _checkSegment(segment, 'segment');
    return ZfaProfileScope._(isRoot ? segment : '$id$_separator$segment');
  }

  /// [key] qualified into this namespace, injectively.
  ///
  /// A key is an opaque string and may contain the path separator; it is
  /// percent-escaped (`%` and `/`) so `named('a').qualify('b/c')` and
  /// `named('a/b').qualify('c')` cannot alias each other on one flat keyspace.
  ///
  /// A root scope qualifies nothing, so a storage built before profiles
  /// existed keeps its exact keys. That compatibility is the one remaining
  /// overlap: a root key may read like a qualified profile key, so a backend
  /// that flattens qualified keys into ONE keyspace keeps root's partition
  /// separate from the named ones.
  String qualify(String key) => isRoot ? key : '$id$_separator${_escape(key)}';

  /// Escapes the separator and the escape character itself, so the result
  /// contains no `/` and [_escape] stays invertible.
  static String _escape(String value) =>
      value.replaceAll('%', '%25').replaceAll(_separator, '%2F');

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
