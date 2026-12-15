part of 'zfa_sync_outbox.dart';

/// Bridges typed entity keys / patches and [ZfaOutboxEntry]'s wire maps
/// (ZFC-023, #79 ruling row 3 / Q19).
///
/// The decoders return zorphy 3.0.3's `ZorphyBoundaryResult<T>` so generated
/// `Patch.fromWire` functions plug in directly without adapter wrappers;
/// inside [ZfaSyncOutbox] a `BoundaryErr` maps to a typed
/// `BoundaryViolationFailure`, never a raw cast.
abstract interface class ZfaOutboxCodec<T extends ZorphyEntityBase<K>, K> {
  Map<String, Object?> encodeKey(K key);
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch);
  ZorphyBoundaryResult<K> decodeKey(Map<String, Object?> wire);
  ZorphyBoundaryResult<ZorphyPatch<T>> decodePatch(Map<String, Object?> wire);
}

/// The kernel's own [ZfaOutboxCodec], derived from the entity's descriptor
/// (#150) — so no consumer ever hand-writes one.
///
/// - [encodeKey] is [zfaEncodePrincipalKey]: a scalar key wrapped under the
///   descriptor's principal-key field name, a composite key inlined in
///   declaration order.
/// - [encodePatch] is the patch's own `toWire()`; [decodePatch] is
///   [patchFromWire], the seam a generated `<Entity>Patch.fromWire` plugs into.
/// - [decodeKey] undoes [encodeKey] through [zfaDecodePrincipalKey] and answers
///   the descriptor's typed key `K` (or a typed boundary failure) — never a raw
///   cast. The descriptor is the single source of the key codec, so no caller
///   supplies a key decoder.
ZfaOutboxCodec<T, K>
zfaDescriptorOutboxCodec<T extends ZorphyEntityBase<K>, K extends Object?>(
  ZorphyEntityDescriptor<T> descriptor, {
  required ZorphyBoundaryResult<ZorphyPatch<T>> Function(
    Map<String, Object?> wire,
  )
  patchFromWire,
}) => _ZfaDescriptorOutboxCodec<T, K>(descriptor, patchFromWire: patchFromWire);

/// The [zfaDescriptorOutboxCodec] implementation: every member delegates to the
/// descriptor (or the generated patch decoder it was handed), so there is no
/// per-entity key/patch wire logic in the kernel.
final class _ZfaDescriptorOutboxCodec<
  T extends ZorphyEntityBase<K>,
  K extends Object?
>
    implements ZfaOutboxCodec<T, K> {
  const _ZfaDescriptorOutboxCodec(
    this._descriptor, {
    required this._patchFromWire,
  });

  final ZorphyEntityDescriptor<T> _descriptor;
  final ZorphyBoundaryResult<ZorphyPatch<T>> Function(Map<String, Object?> wire)
  _patchFromWire;

  @override
  Map<String, Object?> encodeKey(K key) =>
      zfaEncodePrincipalKey(_descriptor, key);

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<T> patch) => patch.toWire();

  @override
  ZorphyBoundaryResult<K> decodeKey(Map<String, Object?> wire) =>
      zfaDecodePrincipalKey<T, K>(_descriptor, wire);

  @override
  ZorphyBoundaryResult<ZorphyPatch<T>> decodePatch(Map<String, Object?> wire) =>
      _patchFromWire(wire);
}

/// One mutation the flush produced: the key it targets, the merged patch to
/// send, and the outbox entry ids it replaces (so a coalesced key can retire
/// several queued entries at once).
///
/// Hand-written because [patch] is a `ZorphyPatch` — a behavior object with
/// `apply`/`compose`/`invert` — which the wire codec cannot encode, so this is
/// not plain data and stays a hand-written value object.
final class ZfaDecodedOutboxMutation {
  final String key;
  final ZorphyPatch<Object?> patch;
  final List<String> replacesEntryIds;

  const ZfaDecodedOutboxMutation({
    required this.key,
    required this.patch,
    required this.replacesEntryIds,
  });
}
