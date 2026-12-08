import 'dart:convert';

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
/// - **Everything else** (`String`, `bool`, `null`) is `jsonEncode`.
String zfaCanonicalJson(Object? value) {
  if (value is Map) {
    final entries =
        value.entries
            .map(
              (entry) => MapEntry<String, String>(
                jsonEncode(entry.key.toString()),
                zfaCanonicalJson(entry.value),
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
  }
  if (value is List) {
    return '[${value.map(zfaCanonicalJson).join(',')}]';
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
/// The two's complement is taken explicitly: Dart's `int` is 64-bit *signed*, so
/// the wrapped product can be negative and `int.toRadixString` would prefix a
/// `-` (a 17-character digest that is no longer the documented hex key).
/// `int.toUnsigned(64)` cannot help — it is the identity for a 64-bit int — so
/// the value goes through `BigInt`, and `padLeft` fills the digests whose
/// leading nibbles are zero.
String zfaCanonicalDigest(Object? value) {
  final canonical = zfaCanonicalJson(value);
  var hash = 0xcbf29ce484222325; // FNV offset basis (64-bit).
  const prime = 0x100000001b3; // FNV prime (64-bit).
  const mask = 0xFFFFFFFFFFFFFFFF; // 64-bit wrap.
  for (final unit in canonical.codeUnits) {
    hash ^= unit;
    // Multiply mod 2^64: the product wraps in Dart's 64-bit two's complement
    // representation, which is the modulo the algorithm asks for.
    hash = (hash * prime) & mask;
  }
  return BigInt.from(hash).toUnsigned(64).toRadixString(16).padLeft(16, '0');
}
