/// The kernel's ONE canonical JSON encoder, and the ONE digest over it
/// (ZFC-B3, zuraffa_core#152).
///
/// Two identities in the durable substrate are derived from a wire payload, and
/// both are persisted — so both are part of an on-disk format:
///
///   - `ZfaTask.taskId` — `<name>@v<version>#<canonical identity>`, the key a
///     caller dedupes and resumes by (`zfa_task_runner.dart`);
///   - `ZfaWalRecordKey.recordId` — `wal-<sequence>-<digest>`, the replay key
///     the supervisor resolves through (`zfa_wal_journal.dart`).
///
/// They were two hand-written copies of the same encoder. A fix to one forks
/// replay identity: the same logical payload would answer one task id and one
/// WAL digest, and a task resumed after a restart would no longer match the
/// record the journal holds. Both now read this file, so the encoder — and the
/// digest built on it — has exactly one definition and one golden test.
library;

import 'dart:convert';

/// A canonical, order-independent JSON rendering of [value].
///
/// * A `Map` is rendered with its entries sorted by **encoded key**, so two
///   maps that differ only in insertion order encode identically — a payload's
///   identity is its content, never the order a caller happened to build it in.
/// * A `List` keeps its order: a list is a sequence, not a set, and `[1, 2]`
///   is a different payload from `[2, 1]`.
/// * Any other value renders through [jsonEncode] (`null`, `bool`, `num`,
///   `String`), and a map key renders through `toString()` before it is
///   encoded, because a wire payload's keys are strings.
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
          // A total order: the key decides, and the encoded value breaks a
          // tie between two keys that stringify identically (`1` and `'1'`).
          // `List.sort` is not stable, so without the tie-break the output
          // would still depend on insertion order for that pair.
          ..sort((a, b) {
            final byKey = a.key.compareTo(b.key);
            return byKey != 0 ? byKey : a.value.compareTo(b.value);
          });
    return '{${entries.map((entry) => '${entry.key}:${entry.value}').join(',')}}';
  }
  if (value is List) {
    return '[${value.map(zfaCanonicalJson).join(',')}]';
  }
  return jsonEncode(value);
}

/// The 16-character lowercase hex digest of [value]'s canonical JSON.
///
/// This is a pure-Dart FNV-1a (64-bit) over [zfaCanonicalJson], deliberately:
/// *no* `crypto` dependency (the Layer 1 dependency floor forbids one), and no
/// `String.hashCode` (per-isolate randomized in Dart, so a digest persisted by
/// one run would not resolve in the next — the exact restart the WAL exists to
/// survive).
///
/// The product wraps in Dart's 64-bit **signed** int, so the hex is taken from
/// the two's complement ([BigInt.toUnsigned]) and `padLeft`ed: a bare
/// `toRadixString(16)` would emit a 17-character `-63c17d…` and every
/// `recordId` would carry a stray `-`.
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
