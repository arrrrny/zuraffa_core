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
    : _byKey = <String, AsyncSlice<T>>{};

  final ZorphyEntityDescriptor<T> _descriptor;

  /// Slices keyed by [_keyText] of their principal key, so two structurally
  /// equal keys from separate decodes address the same slice.
  final Map<String, AsyncSlice<T>> _byKey;

  /// The typed key behind each canonical text, so [keys] still answers the
  /// keys callers stored rather than their canonical rendering.
  final Map<String, Object> _typedKeys = <String, Object>{};

  /// Returns an independent snapshot of this state.
  ///
  /// The copy holds the same slices under the same keys but a fresh backing
  /// map, so mutating the receiver afterwards is not observable through the
  /// snapshot. A controller publishes a copy — never the live instance — so a
  /// reactive subscriber cannot mutate the controller's state behind its back.
  ZfaFeatureState<T> copy() => ZfaFeatureState<T>(descriptor: _descriptor)
    .._byKey.addAll(_byKey)
    .._typedKeys.addAll(_typedKeys);

  /// The descriptor this state keys entities through.
  ZorphyEntityDescriptor<T> get descriptor => _descriptor;

  /// Stores [slice] under [entity]'s principal key, replacing any slice already
  /// there.
  void put(T entity, AsyncSlice<T> slice) {
    final key = _keyOf(entity);
    final text = _keyText(key);
    _typedKeys[text] = key;
    _byKey[text] = slice;
  }

  /// The slice stored under [key], or `null` when none is.
  AsyncSlice<T>? get(Object key) => _byKey[_keyText(key)];

  /// The slice stored under [entity]'s principal key, or `null` when none is.
  AsyncSlice<T>? sliceFor(T entity) => _byKey[_keyText(_keyOf(entity))];

  /// Removes the slice under [key] and reports whether one was removed.
  bool remove(Object key) {
    final text = _keyText(key);
    _typedKeys.remove(text);
    return _byKey.remove(text) != null;
  }

  /// Every key currently held, in insertion order.
  Iterable<Object> get keys => _typedKeys.values;

  /// How many slices are held.
  int get length => _byKey.length;

  Object _keyOf(T entity) => _descriptor.zfaPrincipalKeyOf(entity);
}

/// The canonical text of a principal-key [value], used as the state's map key.
///
/// A `Map`/`List` key compares by identity in Dart, so a composite identity
/// from two decodes would be two entries and [ZfaFeatureState.get] would miss
/// the slice [ZfaFeatureState.put] stored. This renders the value
/// deterministically instead: map entries sorted by their rendered text, list
/// order preserved, every other kind tagged by its runtime type so `1` and
/// `'1'` never collide.
///
/// Every component is [_framed] before it is joined, so the text is injective:
/// a string carrying the delimiters of the encoding (`'x,"b":String:y'`) can
/// never render like the two components it imitates.
///
/// It mirrors the kernel's durable key codec
/// (`zfaCanonicalKeyText`) for the kinds a descriptor emits, but stays local
/// on purpose: a runtime source must not import the durable domain
/// (`test/release/durable_runtime_boundary_test.dart`).
String _keyText(Object? value) {
  if (value is Map) {
    // Any Map, not only Map<String, Object?>: a key decoded as
    // Map<Object, Object?> is the same identity, and its toString order is
    // insertion order.
    final entries =
        value.entries
            .map(
              (entry) =>
                  '${_framed(_keyText(entry.key))}${_framed(_keyText(entry.value))}',
            )
            .toList()
          ..sort();
    return 'm{${entries.join()}}';
  }
  if (value is List) {
    return 'l[${value.map((element) => _framed(_keyText(element))).join()}]';
  }
  return _framed('${value.runtimeType}:$value');
}

/// [text] made self-delimiting: a reader recovers the exact component from the
/// length prefix, so concatenated components can never be ambiguous.
String _framed(String text) => '${text.length}:$text';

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
