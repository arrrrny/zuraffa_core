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
/// `test/release/principal_key_identity_test.dart` enforces that no persisted
/// identity path reaches for `.hashCode`.
///
/// ## Relationship to the descriptor contract
///
/// The v8 design puts `encodeKey`/`decodeKey`/`keyDigest` on the descriptor, and
/// `principalKey: [#sellerId, #sku]` (a multi-field composite key) needs that to
/// name the components (`arrrrny/zorphy#843`, ZRP-W1 — not yet published).
/// Until then a composite key is a `Map<String, Object?>` key value in the
/// entity's single principal-key field: [zfaEncodePrincipalKey] inlines it in
/// declaration order, exactly the `{'sellerId': …, 'sku': …}` shape #843's
/// generated `encodeKey` will emit, and [zfaDecodePrincipalKey] hands it back.
/// When #843 lands, a descriptor's own codec replaces these two functions and
/// the canonical text keeps every digest it produced here.
library;

import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';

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
/// Throws a typed [AppFailure] (code `key.unsupported`) for a kind with no
/// canonical form: an opaque object's `toString()` is not stable across a run, so
/// accepting one would silently key a row by an address.
String zfaCanonicalKeyText(Object? value) {
  if (value == null) return 'n';
  if (value is String) return 's${jsonEncode(value)}';
  if (value is int) return 'i$value';
  if (value is double) return 'd$value';
  if (value is bool) return 'b$value';
  if (value is DateTime) return 't${value.toUtc().toIso8601String()}';
  if (value is Enum) return 'e${jsonEncode(value.name)}';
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

/// [value] in the JSON-safe form a principal key persists as.
///
/// A [DateTime] becomes its UTC ISO-8601 text, an [Enum] its name, a [List] and
/// a `Map<String, Object?>` recurse element by element; every other JSON scalar
/// passes through unchanged. Throws a typed [AppFailure] (code
/// `key.unsupported`) for a kind that has no wire form — a key must survive
/// `jsonEncode`, because an outbox row and a link frame both do.
Object? zfaPrincipalKeyWireValue(Object? value) {
  if (value is DateTime) return value.toUtc().toIso8601String();
  if (value is Enum) return value.name;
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
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  throw _unsupportedPrincipalKey(value);
}

/// The canonical wire map of [key] for [descriptor].
///
/// A **scalar** key (a `String`, `num`, `bool`, `DateTime`, enum or list) is
/// wrapped under [ZorphyEntityDescriptor.principalKeyField]'s name, so every key
/// wire is a map and the boundary validation stays strict and dynamic-free.
///
/// A **composite** key — a `Map<String, Object?>` whose entries are the
/// components, e.g. `{'sellerId': 'acme', 'sku': 'A1'}` — is inlined in
/// declaration order, which is the shape `arrrrny/zorphy#843`'s generated
/// `encodeKey` emits.
Map<String, Object?> zfaEncodePrincipalKey(
  ZorphyEntityDescriptor descriptor,
  Object key,
) {
  if (key is Map<String, Object?>) {
    return <String, Object?>{
      for (final entry in key.entries)
        entry.key: zfaPrincipalKeyWireValue(entry.value),
    };
  }
  return <String, Object?>{
    descriptor.principalKeyField.name: zfaPrincipalKeyWireValue(key),
  };
}

/// Decodes a persisted principal-key [wire] back to a key value.
///
/// The exact inverse of [zfaEncodePrincipalKey]:
///
/// - a single entry named after [ZorphyEntityDescriptor.principalKeyField] is a
///   **scalar** key and answers that value;
/// - any other non-empty map is a **composite** key and answers the map itself;
/// - an empty map, or a single entry holding `null`, is a violation — a
///   principal key is never absent. A [BoundaryErr] is answered, never a throw,
///   so a corrupt row cannot cross this boundary as a raw cast (AGENTS.md rule 4).
///
/// The one ambiguous shape is a composite whose only component is named after
/// the descriptor's key field; it decodes as a scalar, and that answer is pinned
/// by test rather than left to chance.
ZorphyBoundaryResult<Object> zfaDecodePrincipalKey(
  ZorphyEntityDescriptor descriptor,
  Map<String, Object?> wire,
) {
  final fieldName = descriptor.principalKeyField.name;
  if (wire.length == 1 && wire.containsKey(fieldName)) {
    final value = wire[fieldName];
    if (value != null) return BoundaryOk<Object>(value);
    return BoundaryErr<Object>(
      targetType: descriptor.typeName,
      violations: <FieldViolation>[
        FieldViolation(
          path: '/$fieldName',
          expected: 'a non-null principal key',
          actual: 'null',
        ),
      ],
    );
  }
  if (wire.isNotEmpty) return BoundaryOk<Object>(wire);
  return BoundaryErr<Object>(
    targetType: descriptor.typeName,
    violations: <FieldViolation>[
      FieldViolation(
        path: '/$fieldName',
        expected: 'a principal key',
        actual: 'absent',
      ),
    ],
  );
}

/// The identity of [key] for [descriptor]: the canonical text of its wire.
///
/// This is what [ZfaStore] buckets a row by, so `read`/`patch`/`delete` address
/// the same row for an equal key built from a different instance, and never
/// conflate two keys that merely print alike.
String zfaPrincipalKeyDigest(ZorphyEntityDescriptor descriptor, Object key) =>
    zfaCanonicalKeyText(zfaEncodePrincipalKey(descriptor, key));

/// The identity of an already-encoded principal-key [wire].
///
/// The same text [zfaPrincipalKeyDigest] produces for the key the wire was
/// encoded from — the comparison an outbox row and a link frame need, where only
/// the wire survives.
String zfaPrincipalKeyWireDigest(Map<String, Object?> wire) =>
    zfaCanonicalKeyText(wire);

/// Whether [a] and [b] name the same principal key.
///
/// Structural, not by map identity and not by printing: an `int` and the
/// same-looking `String` are different keys, while two equal composite maps
/// built separately are the same one.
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
