/// The kernel's canonical principal-key identity (ZFC-A3, #150).
///
/// A normalized store, an outbox row, a link frame and a replica all have to
/// agree on *which row* they mean. Before this seam every one of them keyed by
/// the raw `Object` a descriptor returned: `Map`/`List` keys compare by
/// identity, the outbox compared key maps by hand, and the entry id stringified
/// key values with `toString()` — so `1` and `'1'` produced one row and two
/// equal `List` keys produced two. Identity is therefore defined here, once, as
/// a **canonical text**: the key's wire form rendered deterministically.
///
/// ## Why the wire form, not the value
///
/// The canonical text is built from [zfaEncodePrincipalKey]'s output — the same
/// `Map<String, Object?>` an outbox row persists and a link frame carries — so a
/// replica that holds only the wire agrees with the origin bit for bit. Rendering
/// the raw value instead would make a `DateTime` key and its ISO-8601 wire two
/// different identities, and a replica could never address the row it received.
///
/// ## Why not a hashCode
///
/// `String.hashCode` (and `Object.hashCode` on a value type that leaves it
/// defaulted) is randomized per isolate in Dart, so a digest built on it changes
/// across the process restarts a WAL, an outbox or a persisted store exists to
/// survive — and two distinct keys can silently share a bucket. [zfaCanonicalKeyText]
/// is injective by construction (every kind is type-tagged, map entries are
/// sorted), so it is a *canonical form*, not a hash: no collision is possible,
/// which is the property an identity needs.
///
/// The text is only as injective as the wire it renders, which is why
/// [zfaEncodePrincipalKey] shapes the wire by the descriptor's identity
/// arity: a scalar descriptor wraps the key under its field name (so a
/// Map-valued key field stays one component), while a composite one marks the
/// components with a reserved envelope entry.
/// `test/release/principal_key_identity_test.dart` enforces that no persisted
/// identity path reaches for `.hashCode`.
///
/// ## Relationship to the descriptor contract
///
/// `zorphy_annotation` 3.3.3 published `encodeKey`/`keyDigest`/`principalKeyFields`
/// on [ZorphyEntityDescriptor] and moved the scalar `principalKeyField` /
/// `principalKeyOf` pair onto [ZorphySingleKeyDescriptor], so a caller that
/// assumes ONE key gets a compile error instead of a runtime surprise
/// (`arrrrny/zorphy#843`, ZRP-W1). Core's store stays generic over the base
/// interface and reads a descriptor's identity through
/// [ZfaDescriptorPrincipalKey] below: the scalar surface it always had, derived
/// from the composite-safe one, and the components map for a descriptor that
/// declares `principalKey: [#sellerId, #sku]`. That map is exactly the shape
/// [zfaEncodePrincipalKey] envelopes under `@key`, so a persisted digest is
/// unchanged by the release.
library;

export '../../runtime/descriptor/zfa_descriptor_key.dart';

import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/descriptor/zfa_descriptor_key.dart';
import '../../runtime/failure/app_failure.dart';

/// The reserved entry that marks a key wire as the COMPOSITE shape.
///
/// A principal-key field name is a Dart identifier, so it can never contain
/// `@`: no scalar wrap and no composite component can collide with this entry.
/// Without it the two shapes share a wire whenever a scalar equals a
/// single-component map named after the key field (`'x'` vs `{'key': 'x'}`),
/// and the digest would address one row for two different keys.
const String _compositeEnvelope = '@key';

/// The deepest nesting a principal key may have before it is refused (see
/// [_validateKeyStructure]); a chain deeper than this has no canonical form
/// within a bounded traversal.
const int _maxPrincipalKeyDepth = 64;

/// The canonical, type-tagged text of a principal-key [value].
///
/// Every kind is tagged (`i`, `d`, `s`, `b`, `t`, `e`, `l`, `m`, `n`) so values
/// that print alike cannot share a text: `1` is `i1` while `'1'` is `s"1"`, and
/// `[1, 2]` is `l[i1,i2]` while `[2, 1]` is not. A [Map]'s entries are sorted by
/// key, so two equal maps agree regardless of insertion order; a [List] keeps its
/// order, because a list is ordered identity.
///
/// [DateTime] renders as its UTC instant and an [Enum] as its name — the same
/// forms [zfaPrincipalKeyWireValue] puts on the wire, so a persisted key and a
/// live one digest identically.
///
/// Binary [TypedData] (not just [Uint8List]: `Int8List`, `Float64List`, …) is
/// refused — it has no canonical text and must not be keyed as the plain
/// `List<int>`/`List<double>` it also is. A cyclic structure, or one nested
/// deeper than [_maxPrincipalKeyDepth], is refused rather than recursed into: a
/// cycle has no finite text and an unbounded depth would stack-overflow.
///
/// Throws a typed [AppFailure] (code `key.unsupported`) for a kind with no
/// canonical form: an opaque object's `toString()` is not stable across a run, so
/// accepting one would silently key a row by an address.
String zfaCanonicalKeyText(Object? value) {
  _validateKeyStructure(value);
  if (value == null) return 'n';
  if (value is String) return 's${jsonEncode(value)}';
  if (value is int) return 'i$value';
  if (value is double) {
    // `double` is not an equality class as printed: `0.0 == -0.0` but their
    // texts differ, and a non-finite value has no JSON form at all. Normalize
    // the signed zero and refuse NaN/Infinity, so the text is injective on
    // values that compare equal and every accepted value survives jsonEncode.
    if (!value.isFinite) throw _unsupportedPrincipalKey(value);
    return 'd${value == 0 ? 0.0 : value}';
  }
  if (value is bool) return 'b$value';
  if (value is DateTime) return 't${value.toUtc().toIso8601String()}';
  if (value is Enum) return 'e${jsonEncode(value.name)}';
  if (value is TypedData) {
    // A TypedData list IS a List (an Int8List is a List<int>), so the List
    // branch below would key it exactly like the equivalent int list. Binary
    // has no canonical text (a binary key would need a base64 wire form the
    // kernel does not define), so it is refused, not silently keyed.
    throw _unsupportedPrincipalKey(value);
  }
  if (value is List) {
    return 'l[${value.map(zfaCanonicalKeyText).join(',')}]';
  }
  if (value is Map<String, Object?>) {
    final keys = value.keys.toList()..sort();
    final entries = keys.map(
      (key) => '${jsonEncode(key)}:${zfaCanonicalKeyText(value[key])}',
    );
    return 'm{${entries.join(',')}}';
  }
  throw _unsupportedPrincipalKey(value);
}

/// Walks [value] and fails closed on a cycle or a nesting deeper than
/// [_maxPrincipalKeyDepth]. Structural only — it builds no canonical text, so
/// [zfaCanonicalKeyText] and [zfaPrincipalKeyWireValue] stay the single
/// json-encoding entry points (canonical_json.dart#152).
void _validateKeyStructure(Object? value) {
  _walkKey(value, 0, HashSet<Object>.identity());
}

void _walkKey(Object? value, int depth, Set<Object> seen) {
  if (depth > _maxPrincipalKeyDepth) {
    throw _unboundedKeyStructure('is nested too deeply');
  }
  if (value is List) {
    if (!seen.add(value)) throw _unboundedKeyStructure('contains a cycle');
    try {
      for (final element in value) {
        _walkKey(element, depth + 1, seen);
      }
    } finally {
      seen.remove(value);
    }
  } else if (value is Map<String, Object?>) {
    if (!seen.add(value)) throw _unboundedKeyStructure('contains a cycle');
    try {
      for (final entry in value.entries) {
        _walkKey(entry.value, depth + 1, seen);
      }
    } finally {
      seen.remove(value);
    }
  }
}

/// Refusal for a key structure the canonical form cannot represent: a cycle
/// (no finite text) or a nesting beyond [_maxPrincipalKeyDepth].
AppFailure _unboundedKeyStructure(String reason) =>
    AppFailure.boundaryViolation(
      message:
          'A principal key $reason; keys must be acyclic and no deeper '
          'than $_maxPrincipalKeyDepth levels',
      violations: <FieldViolation>[
        FieldViolation(
          path: '',
          expected: 'an acyclic key within the depth bound',
          actual: reason,
          code: 'key.unsupported',
        ),
      ],
      code: 'key.unsupported',
    );

/// [value] in the JSON-safe form a principal key persists as.
///
/// A [DateTime] becomes its UTC ISO-8601 text, an [Enum] its name, a [List] and
/// a `Map<String, Object?>` recurse element by element; every other JSON scalar
/// passes through unchanged. Binary [TypedData] (not just [Uint8List]:
/// `Int8List`, `Float64List`, …) has no wire form and is refused rather than
/// keyed as the plain list it also is, and a cyclic or over-deep structure is
/// refused (see [zfaCanonicalKeyText]). Throws a typed [AppFailure] (code
/// `key.unsupported`) for a kind that has no wire form — a key must survive
/// `jsonEncode`, because an outbox row and a link frame both do.
Object? zfaPrincipalKeyWireValue(Object? value) {
  _validateKeyStructure(value);
  if (value is DateTime) return value.toUtc().toIso8601String();
  if (value is Enum) return value.name;
  if (value is TypedData) {
    // See [zfaCanonicalKeyText]: TypedData matches the List branch but has no
    // declared key wire form, so it is refused instead of keyed as a list.
    throw _unsupportedPrincipalKey(value);
  }
  if (value is List) {
    return <Object?>[
      for (final element in value) zfaPrincipalKeyWireValue(element),
    ];
  }
  if (value is Map<String, Object?>) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key: zfaPrincipalKeyWireValue(entry.value),
    };
  }
  if (value is double) {
    // Same canonicalization as [zfaCanonicalKeyText]: `-0.0` persists as
    // `0.0`, and a non-finite double is refused because jsonEncode throws on
    // it at the storage boundary.
    if (!value.isFinite) throw _unsupportedPrincipalKey(value);
    return value == 0 ? 0.0 : value;
  }
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  throw _unsupportedPrincipalKey(value);
}

/// The canonical wire map of [key] for [descriptor].
///
/// [key] is nullable so a descriptor whose entity key type is `Object?` can
/// encode it: a null scalar key persists as the field's null wire, while a
/// composite descriptor still refuses anything that is not a components map.
/// This is the codec/outbox path only: [zfaPrincipalKeyDigest] and the [ZfaStore]
/// key path still take a non-null key, because a stored row must be addressable
/// by an identity (an absent component is refused as `key.absent`).
///
/// The descriptor's declared identity arity decides the shape, never the key's
/// runtime type:
///
/// - a **composite** descriptor ([ZorphyEntityDescriptor.principalKeyFields]
///   carries several components) envelopes [key]'s components under the
///   reserved [ZorphyEntityDescriptor] entry `@key`, in declaration order. The
///   envelope is what keeps the encoding injective: a field name is a Dart
///   identifier and can never be `@key`, so a scalar equal to a
///   single-component map named after the key field cannot collapse onto the
///   composite's wire. [key] must be the components map
///   [ZorphyEntityDescriptor.encodeKey] emits (what
///   `ZfaDescriptorPrincipalKey.zfaPrincipalKeyOf` answers): the typed `K` a
///   generated [ZorphyEntityDescriptor.decodeKey] returns for a composite
///   identity is a RECORD (zorphy#997). A POSITIONAL record is accepted here:
///   its components bind in declaration order and map onto the principal-key
///   field names without reflection. A NAMED record, a record whose arity
///   differs from the descriptor, and any other non-map key are refused
///   (`key.unsupported`) — named fields need literal patterns Dart cannot
///   synthesize, so they stay a typed refusal (issue 656; the named-record
///   consumer conversion is codegen's, `zuraffa_codegen#2146`).
/// - a **scalar** descriptor wraps [key] under its key field's name, so every
///   key wire is a map and the boundary validation stays strict and
///   dynamic-free. A Map-valued key field stays one component under its own
///   name instead of being mistaken for a composite identity.
Map<String, Object?> zfaEncodePrincipalKey(
  ZorphyEntityDescriptor descriptor,
  Object? key,
) {
  if (descriptor.principalKeyFields.length > 1) {
    if (key is Map<String, Object?>) {
      return <String, Object?>{
        _compositeEnvelope: <String, Object?>{
          for (final entry in key.entries)
            entry.key: zfaPrincipalKeyWireValue(entry.value),
        },
      };
    }
    // Mirror-free positional-record path (issue 656): a Dart positional record
    // matches fixed-arity record patterns and binds in declaration order, so it
    // maps onto the descriptor's principal-key field names with no reflection.
    // A named record, a record whose arity differs from the descriptor, and any
    // other non-map key are refused below (fail closed).
    final List<Object?>? positional = switch (key) {
      (Object? f0, Object? f1) => <Object?>[f0, f1],
      (Object? f0, Object? f1, Object? f2) => <Object?>[f0, f1, f2],
      _ => null,
    };
    if (positional == null ||
        positional.length != descriptor.principalKeyFields.length) {
      throw _unsupportedPrincipalKey(key);
    }
    return _compositeKeyWire(descriptor, positional);
  }
  return <String, Object?>{
    descriptor.zfaPrincipalKeyField.name: zfaPrincipalKeyWireValue(key),
  };
}

/// The composite envelope for [components], each component under its descriptor
/// field name in declaration order — the wire a positional record maps onto.
/// The caller guarantees [components].length == descriptor.principalKeyFields.length.
Map<String, Object?> _compositeKeyWire(
  ZorphyEntityDescriptor descriptor,
  List<Object?> components,
) {
  return <String, Object?>{
    _compositeEnvelope: <String, Object?>{
      for (var i = 0; i < components.length; i++)
        descriptor.principalKeyFields[i].name: zfaPrincipalKeyWireValue(
          components[i],
        ),
    },
  };
}

/// Decodes a persisted principal-key [wire] back to the entity's typed key.
///
/// The descriptor is the single source of the key codec: the wire is unwrapped
/// from [zfaEncodePrincipalKey]'s composite envelope when it carries one, and
/// the components map (or the scalar wire) is handed to
/// [ZorphyEntityDescriptor.decodeKey], which validates every component against
/// its declared type and answers the entity's generated key type `K` (a record
/// for a composite identity, the field's type for a scalar one).
///
/// The envelope stays a kernel concept: a descriptor knows nothing about
/// `@key`, so [zfaEncodePrincipalKey]'s reserved entry is stripped here before
/// the descriptor sees the map. A legacy unenveloped composite wire is the
/// descriptor's own `encodeKey` shape and decodes unchanged.
///
/// A SINGLE-key descriptor keeps decoding the pre-arity wire too: before the
/// shape was decided by arity, ANY `Map` key was enveloped, so an `@key`
/// envelope on this descriptor means "the key VALUE was a map", not "these are
/// composite components". It is rewrapped under the key field's name before
/// [ZorphyEntityDescriptor.decodeKey] sees it. The envelope is a composite
/// marker only for a descriptor that declares a composite identity.
///
/// `K` is the descriptor's own key type, so a generated composite descriptor
/// answers its key RECORD here (zorphy#997). A POSITIONAL record is the one
/// record shape [zfaEncodePrincipalKey] takes back (its components bind in
/// declaration order); a NAMED record, or a record whose arity differs from the
/// descriptor, is still refused (`key.unsupported`), as is a record used as a
/// component value. A caller holding a decoded NAMED key keeps the wire it
/// decoded from, or re-derives the map from the entity.
///
/// `K` may be nullable: an erased caller holding [ZorphyEntityBase]`<Object?>`
/// names `Object?`, and the descriptor still decides whether the decoded value
/// is a valid key (a missing or null component is its [BoundaryErr]).
///
/// An empty envelope, a non-map envelope, or any other violation is answered as
/// a [BoundaryErr], never a throw, so a corrupt row cannot cross this boundary
/// as a raw cast (AGENTS.md rule 4). A decoded value outside a narrower `K` (a
/// scalar wire handed to a composite descriptor, say) is a violation too, never
/// an unchecked cast. With `K = Object?` the membership check admits every
/// value, null included, so the descriptor's [ZorphyEntityDescriptor.decodeKey]
/// is what validates the key.
ZorphyBoundaryResult<K> zfaDecodePrincipalKey<
  T extends ZorphyEntityBase<K>,
  K extends Object?
>(ZorphyEntityDescriptor<T> descriptor, Map<String, Object?> wire) {
  final Map<String, Object?> encoded;
  if (wire.length == 1 && wire.containsKey(_compositeEnvelope)) {
    final components = wire[_compositeEnvelope];
    if (components is! Map<String, Object?> || components.isEmpty) {
      return BoundaryErr<K>(
        targetType: descriptor.typeName,
        violations: <FieldViolation>[
          FieldViolation(
            path: '/$_compositeEnvelope',
            expected: 'a non-empty composite principal key',
            actual: components == null
                ? 'null'
                : ZorphyPatchWire.describe(components),
          ),
        ],
      );
    }
    // Before the wire was shaped by arity, ANY Map key was enveloped, so on a
    // single-key descriptor the envelope wraps the key VALUE: rewrap it under
    // the field name, which is the components map `decodeKey` reads.
    encoded = descriptor.principalKeyFields.length == 1
        ? <String, Object?>{descriptor.zfaPrincipalKeyField.name: components}
        : components;
  } else {
    encoded = wire;
  }
  final decoded = descriptor.decodeKey(encoded);
  if (decoded is BoundaryOk<Object?>) {
    final value = decoded.value;
    if (value is K) return BoundaryOk<K>(value);
    return BoundaryErr<K>(
      targetType: descriptor.typeName,
      violations: <FieldViolation>[
        FieldViolation(
          path: '',
          expected: '$K',
          actual: ZorphyPatchWire.describe(encoded),
        ),
      ],
    );
  }
  final error = decoded as BoundaryErr<Object?>;
  return BoundaryErr<K>(
    targetType: error.targetType,
    violations: error.violations,
  );
}

/// The identity of [key] for [descriptor]: the canonical text of its wire.
///
/// This is what [ZfaStore] buckets a row by, so `read`/`patch`/`delete` address
/// the same row for an equal key built from a different instance, and never
/// conflate two keys that merely print alike.
String zfaPrincipalKeyDigest(ZorphyEntityDescriptor descriptor, Object key) =>
    zfaPrincipalKeyWireDigest(zfaEncodePrincipalKey(descriptor, key));

/// The identity of an already-encoded principal-key [wire].
///
/// The same text [zfaPrincipalKeyDigest] produces for the key the wire was
/// encoded from — the comparison an outbox row and a link frame need, where only
/// the wire survives.
///
/// A single-key descriptor's `Map`-valued key answers the PRE-ARITY text: see
/// [_identityWire] for why both shapes must digest alike.
String zfaPrincipalKeyWireDigest(Map<String, Object?> wire) =>
    zfaCanonicalKeyText(_identityWire(wire));

/// [wire] in the one identity shape every kernel version agrees on.
///
/// Before [zfaEncodePrincipalKey] shaped a key by the descriptor's identity
/// arity, ANY `Map` key was enveloped under `@key`. A single-key descriptor
/// whose key field is `Map`-valued therefore persisted `{'@key': {...}}`, while
/// it now persists `{'field': {...}}` — the same identity, two wires. A digest
/// is persisted (a store bucket, an outbox index, an entry id), so the canonical
/// form answers the pre-arity text for both: a pending entry written before the
/// upgrade stays addressable by the key a replica computes after it, and
/// [zfaDecodePrincipalKey] decodes either shape.
///
/// The rule is the legacy one exactly: a single-entry wire that is not already
/// the envelope, whose value is a map, was a scalar key whose value was that
/// map. A composite wire already carries the envelope and is left alone.
Map<String, Object?> _identityWire(Map<String, Object?> wire) {
  if (wire.length != 1) return wire;
  final entry = wire.entries.single;
  if (entry.key == _compositeEnvelope) return wire;
  final value = entry.value;
  if (value is! Map<String, Object?>) return wire;
  return <String, Object?>{_compositeEnvelope: value};
}

/// Whether [a] and [b] name the same principal key.
///
/// Structural, not by map identity and not by printing: an `int` and the
/// same-looking `String` are different keys, while two equal composite maps
/// built separately are the same one. A pre-arity `@key` envelope and the
/// arity-shaped wire that replaced it are the same key too, because
/// [zfaPrincipalKeyWireDigest] normalizes both onto one identity.
bool zfaSamePrincipalKey(Map<String, Object?> a, Map<String, Object?> b) =>
    zfaPrincipalKeyWireDigest(a) == zfaPrincipalKeyWireDigest(b);

/// The typed refusal for a key kind with no canonical/wire form.
///
/// A boundary failure, not a `StateError`: the value reached the kernel through
/// a descriptor, so the caller gets the same typed failure shape every other
/// boundary answers (AGENTS.md rule 4).
AppFailure _unsupportedPrincipalKey(Object? value) =>
    AppFailure.boundaryViolation(
      message:
          'A principal key of runtime type ${value.runtimeType} has no '
          'canonical form; a key must be null, a String, num, bool, DateTime, '
          'enum, List or Map<String, Object?>',
      violations: <FieldViolation>[
        FieldViolation(
          path: '',
          expected: 'a JSON value kind',
          actual: ZorphyPatchWire.describe(value),
          code: 'key.unsupported',
        ),
      ],
      code: 'key.unsupported',
    );
