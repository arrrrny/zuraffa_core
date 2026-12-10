// 3.3.4's deprecated scalar shim collides with core's fail-closed
// ZfaDescriptorPrincipalKey; core keeps its own.
import 'package:zorphy_annotation/zorphy_annotation.dart'
    hide ZorphyScalarKeyAccess;

import 'async_slice.dart';
import '../descriptor/zfa_descriptor_key.dart';

/// A feature's normalized async state (ZFC-010): one [AsyncSlice] per entity,
/// keyed by the entity's principal key.
///
/// The state is *normalized* through a [ZorphyEntityDescriptor] — the same
/// reflection-free descriptor the [ZfaStore] resolves keys through (AGENTS.md
/// rule 1). [put] reads the entity's principal key via
/// [ZorphyEntityDescriptor.zfaPrincipalKeyOf] and stores the slice under it, so two
/// entities of the same type never collide and a slice is addressed by key, not
/// by the whole entity.
///
/// [T] is the entity type the slices carry; the descriptor is the authority on
/// its identity.
final class ZfaFeatureState<T extends ZorphyEntityBase> {
  /// Creates an empty state that keys entities through [_descriptor].
  ZfaFeatureState({required this._descriptor})
    : _byKey = <Object, AsyncSlice<T>>{};

  final ZorphyEntityDescriptor<T> _descriptor;
  final Map<Object, AsyncSlice<T>> _byKey;

  /// Returns an independent snapshot of this state.
  ///
  /// The copy holds the same slices under the same keys but a fresh backing
  /// map, so mutating the receiver afterwards is not observable through the
  /// snapshot. A controller publishes a copy — never the live instance — so a
  /// reactive subscriber cannot mutate the controller's state behind its back.
  ZfaFeatureState<T> copy() =>
      ZfaFeatureState<T>(descriptor: _descriptor).._byKey.addAll(_byKey);

  /// The descriptor this state keys entities through.
  ZorphyEntityDescriptor<T> get descriptor => _descriptor;

  /// Stores [slice] under [entity]'s principal key, replacing any slice already
  /// there.
  void put(T entity, AsyncSlice<T> slice) {
    _byKey[_keyOf(entity)] = slice;
  }

  /// The slice stored under [key], or `null` when none is.
  AsyncSlice<T>? get(Object key) => _byKey[key];

  /// The slice stored under [entity]'s principal key, or `null` when none is.
  AsyncSlice<T>? sliceFor(T entity) => _byKey[_keyOf(entity)];

  /// Removes the slice under [key] and reports whether one was removed.
  bool remove(Object key) => _byKey.remove(key) != null;

  /// Every key currently held, in insertion order.
  Iterable<Object> get keys => _byKey.keys;

  /// How many slices are held.
  int get length => _byKey.length;

  Object _keyOf(T entity) => _descriptor.zfaPrincipalKeyOf(entity);
}

/// An in-progress, composable patch draft over an entity of type [T] (ZFC-010).
///
/// A draft wraps an optional [ZorphyPatch] and lets a producer accumulate
/// field changes with [merge] before committing. It is a *value*: [merge]
/// returns a new draft and leaves the receiver untouched, so a draft can be
/// branched or replayed. An empty draft carries no patch and renders as an
/// empty wire map.
final class PatchDraft<T> {
  /// Creates a draft wrapping [initial], or an empty one when omitted.
  const PatchDraft({ZorphyPatch<T>? initial}) : _patch = initial;

  final ZorphyPatch<T>? _patch;

  /// The wrapped patch, or `null` when the draft is empty.
  ZorphyPatch<T>? get patch => _patch;

  /// Whether this draft carries no patch.
  bool get isEmpty => _patch == null;

  /// The wire form of the wrapped patch, or an empty map when the draft is
  /// empty.
  Map<String, Object?> toWire() =>
      _patch?.toWire() ?? const <String, Object?>{};

  /// Returns a new draft with [next] composed onto this one.
  ///
  /// On an empty draft [next] becomes the draft's patch; otherwise the two are
  /// composed left-to-right, so the result applies this draft first and [next]
  /// second.
  PatchDraft<T> merge(ZorphyPatch<T> next) {
    final current = _patch;
    return PatchDraft<T>(
      initial: current == null ? next : current.compose(next),
    );
  }
}
