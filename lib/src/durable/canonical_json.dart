import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The canonical JSON encoding the durable substrate persists (zuraffa_core#152).
///
/// Two identities are built from it and both outlive the process:
///
/// - `ZfaTask.taskId` — `'$name@v$version#<zfaCanonicalJson(identity)>'`, the
///   key `runOrResume` looks a task up by.
/// - `ZfaWalRecord.recordId` — `'wal-<sequence>-<zfaCanonicalDigest(wire)>'`, the
///   key a commit or a compaction names, and the digest `resolveIntent` checks
///   the payload against.
///
/// The encoding is therefore part of the on-disk format, not an implementation
/// detail: **changing it forks replay identity**. A task written under the old
/// encoding is no longer found by `runOrResume` after the change, and a WAL
/// record's digest no longer matches its payload
/// (`corrupt_wal_intent_payload`). `test/durable/canonical/canonical_json_golden_test.dart`
/// pins it with a checked-in fixture, so any change is a deliberate, reviewed
/// break that ships with a migration note — never an accident of an unrelated
/// refactor. This is the ONE canonical encoder in `lib/`: the task runner and
/// the WAL journal both call it, and `tool/check_invariants.dart` fails on a
/// second copy.
///
/// **Not the intent digest.** `zorphy_annotation` also ships a canonical
/// encoder, [ZorphyIntentDigest] (`intent.dart`): it serializes
/// `{'intentName': …, 'fields': …}` with sorted object keys and takes a
/// **SHA-256 over the UTF-8 bytes**. It answers a different question and is
/// deliberately not substituted here. The intent digest names one intent's
/// *meaning* for in-process dedup and equality; this encoding names a
/// *persisted record* and is pinned by a golden fixture, hashed with FNV-1a
/// over UTF-16 code units. Swapping one for the other would fork every
/// `taskId` and WAL `recordId` already on disk. Use
/// [ZorphyIntentDigest.compute] for intent identity and this encoder for
/// durable identity.
///
/// The rules, in full:
///
/// - A **map** is encoded as an object whose entries are sorted by their
///   **encoded** key (`jsonEncode(key.toString())`, so the quote and any escape
///   sequence are part of the ordering), sorted with `String.compareTo` — that
///   is code-unit order, not locale order, because a locale-dependent
///   comparison would differ on a host with a different collation and move
///   every digest with it. The key is stringified, so a non-`String` key is
///   encoded by its `toString()`. Two distinct keys that stringify to the same
///   JSON key (`1` and `'1'`) are refused with a [FormatException]: the object
///   would carry the duplicate key twice and no reader could decode the
///   identity back. Non-ASCII keys are emitted literally, as `dart:convert`
///   emits them.
/// - A **list** keeps its order: `[a,b]`.
/// - A **number**: `jsonEncode(1)` is `1` and `jsonEncode(1.0)` is `1.0`, so an
///   int and its equal double are **different identities** and their digests
///   differ. That is deliberate and it is the rule the identity map's producer
///   must satisfy: **an identity map carries ints for counts, versions and
///   quantities, and doubles only where the domain value is fractional** (a
///   price, a rate). JSON decoding normalizes `1` to an int and `1.0` to a
///   double, and a producer that alternates between the two — `json['qty']`
///   from a decoder versus a Dart literal — silently produces a second identity
///   for the same logical input. `-0.0` keeps its sign and is a distinct
///   identity from `0.0`.
/// - A **non-finite double** (`NaN`, `Infinity`, `-Infinity`) is refused with a
///   [FormatException]: JSON has no literal for it, so encoding one would
///   persist an identity no reader could decode back.
/// - A **`ZorphyWireEncodable`** (a Zorphy archetype or patch) is encoded as
///   its `toWire()` map, recursively: the map's keys sort by the same rule and
///   every nested value goes through this encoder. A `@ZorphyValue` exposes
///   `toWire()`, never `toJson()`, so without this branch an identity carrying
///   one (a `ScrapeTarget`, a `SellerKey`) threw `JsonUnsupportedObjectError`.
///   **Migration note:** a value that also had a working `toJson()` (every
///   generated archetype declares `toJson() => toWire()`) used to reach the
///   `jsonEncode` fallback, which serialized its wire map in field insertion
///   order; it now sorts. An identity persisted with such a value therefore no
///   longer reproduces: its task is no longer found by `runOrResume`, and its
///   WAL record reads `corrupt_wal_intent_payload` (the two consequences the
///   header names). Nothing on disk is migrated here: drain or discard such a
///   task or WAL segment before upgrading. The `Enum` branch below cannot fork
///   an identity, because an enum threw before it.
/// - An **`Enum`** is encoded by its `name` (`jsonEncode(value.name)`), never
///   its index or `toString()`: an index renumbers when a constant is inserted,
///   and `toString()` prefixes the type.
/// - **Everything else** (`String`, `bool`, `null`) is `jsonEncode`.
/// - A container (`Map`, `List`, or a `ZorphyWireEncodable` wire map) reached
///   at a depth greater than `maxDepth` (default 64) throws a
///   [FormatException], and a container already being encoded on the current
///   path (a cycle) throws a [FormatException] instead of overflowing the
///   isolate. Shared non-cyclic references (a diamond) encode normally: the
///   active set is path-scoped and released in a `finally`.
String zfaCanonicalJson(Object? value, {int maxDepth = 64}) {
  return _encodeCanonical(value, 0, maxDepth, Set<Object>.identity());
}

/// The recursive core of [zfaCanonicalJson]: the same encoding rules with the
/// cycle and depth guards applied per container.
///
/// `depth` is the container's own depth (the root is 0); `active` holds the
/// containers on the current path, identity-compared and released in a
/// `finally`, so a shared non-cyclic reference encodes identically and a
/// cycle is refused while it is still active.
String _encodeCanonical(
  Object? value,
  int depth,
  int maxDepth,
  Set<Object> active,
) {
  if (value is Map) {
    if (depth > maxDepth) {
      throw FormatException('zfaCanonicalJson exceeded maxDepth ($maxDepth).');
    }
    if (!active.add(value)) {
      throw FormatException('zfaCanonicalJson cannot encode a cyclic value.');
    }
    try {
      final entries =
          value.entries
              .map(
                (entry) => MapEntry<String, String>(
                  jsonEncode(entry.key.toString()),
                  _encodeCanonical(entry.value, depth + 1, maxDepth, active),
                ),
              )
              .toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      for (var i = 1; i < entries.length; i++) {
        if (entries[i - 1].key == entries[i].key) {
          throw FormatException(
            'zfaCanonicalJson cannot encode two map keys that stringify to the '
            'same JSON key (${entries[i].key}): the identity would not decode '
            'back.',
          );
        }
      }
      return '{${entries.map((entry) => '${entry.key}:${entry.value}').join(',')}}';
    } finally {
      active.remove(value);
    }
  }
  if (value is List) {
    if (depth > maxDepth) {
      throw FormatException('zfaCanonicalJson exceeded maxDepth ($maxDepth).');
    }
    if (!active.add(value)) {
      throw FormatException('zfaCanonicalJson cannot encode a cyclic value.');
    }
    try {
      return '[${value.map((e) => _encodeCanonical(e, depth + 1, maxDepth, active)).join(',')}]';
    } finally {
      active.remove(value);
    }
  }
  if (value is num) {
    if (value is double && !value.isFinite) {
      throw FormatException(
        'zfaCanonicalJson cannot encode a non-finite number ($value): JSON has '
        'no NaN or Infinity literal, so the identity it would persist could '
        'never be decoded back. Use null, or omit the field, for "unknown".',
        value,
      );
    }
    return jsonEncode(value);
  }
  if (value is ZorphyWireEncodable) {
    if (depth > maxDepth) {
      throw FormatException('zfaCanonicalJson exceeded maxDepth ($maxDepth).');
    }
    if (!active.add(value)) {
      throw FormatException('zfaCanonicalJson cannot encode a cyclic value.');
    }
    try {
      return _encodeCanonical(value.toWire(), depth + 1, maxDepth, active);
    } finally {
      active.remove(value);
    }
  }
  if (value is Enum) {
    return jsonEncode(value.name);
  }
  return jsonEncode(value);
}

/// The FNV-1a (64-bit) digest of [zfaCanonicalJson] of [value], as 16 lowercase
/// hex characters.
///
/// This is the WAL intent digest: `ZfaWalJournal.computeIntentDigest` delegates
/// here, and `ZfaWalRecord.key.recordId` persists it. It MUST be reproducible
/// across the process restarts the WAL exists to survive, so it is a pure
/// FNV-1a over the canonical encoding — `Object.hashCode` is per-isolate
/// randomized in Dart and is unusable here, and `package:crypto` is outside the
/// Layer 1 dependency floor.
///
/// The FNV-1a loop hashes the **UTF-16 code units** of the canonical string
/// (`String.codeUnits`), not its UTF-8 bytes. A cross-language WAL reader must
/// hash the same units to agree with a persisted digest, and changing the unit
/// (or the encoding) forks every record id already on disk.
///
/// The arithmetic runs on [BigInt] end to end, never on `int`: a 64-bit
/// integer literal is a hard compile error on the JavaScript target
/// ("can't be represented exactly in JavaScript", zuraffa#2434), and even a
/// literal-free `int` loop would lose precision there because a web `int` is a
/// double. [BigInt] is exact on every target, so one implementation produces
/// the same persisted digest on the VM, the web and wasm. `padLeft` fills the
/// digests whose leading nibbles are zero.
String zfaCanonicalDigest(Object? value) {
  final canonical = zfaCanonicalJson(value);
  var hash = _fnvOffsetBasis;
  for (final unit in canonical.codeUnits) {
    hash = ((hash ^ BigInt.from(unit)) * _fnvPrime) & _mask64;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

/// FNV-1a 64-bit offset basis: `0xcbf29ce484222325`.
final BigInt _fnvOffsetBasis = BigInt.parse('cbf29ce484222325', radix: 16);

/// FNV-1a 64-bit prime: `0x100000001b3`.
final BigInt _fnvPrime = BigInt.parse('100000001b3', radix: 16);

/// The 64-bit wrap, `2^64 - 1`.
final BigInt _mask64 = (BigInt.one << 64) - BigInt.one;
