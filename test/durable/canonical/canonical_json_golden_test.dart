import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

/// The golden pin for the canonical JSON encoding (zuraffa_core#152).
///
/// [zfaCanonicalJson] and [zfaCanonicalDigest] define the two persisted
/// identities the durable substrate depends on — `ZfaTask.taskId`
/// (`'$name@v$version#<canonical(extractIdentity(input))>'`) and
/// `ZfaWalRecord.recordId` (`'wal-<sequence>-<digest>'`). A change to either
/// number formatting, key ordering or a `null` rendering silently forks
/// replay identity: a task written under the old encoding is no longer found
/// by `runOrResume`, and a WAL record's digest no longer matches its payload
/// (`corrupt_wal_intent_payload`).
///
/// `fixtures/canonical_json_golden.json` is therefore checked in and asserted
/// against here: the fixture is the encoding, and a diff in it is a
/// deliberate, reviewed break that ships with a migration note — never an
/// accident of an unrelated refactor.
void main() {
  final fixtureFile = File(
    'test/durable/canonical/fixtures/canonical_json_golden.json',
  );
  final fixture = jsonDecode(fixtureFile.readAsStringSync()) as Map;

  group('the golden fixture pins the canonical encoding', () {
    final cases = (fixture['cases'] as List).cast<Map<String, Object?>>();

    test(
      'the fixture is present and covers every shape the encoder handles',
      () {
        // A trimmed fixture would still pass every assertion below, so the
        // coverage of the case list is itself pinned.
        expect(
          cases.map((c) => c['name']).toSet(),
          containsAll(<String>[
            'empty map',
            'empty list',
            'empty nested containers',
            'flat map sorted by key',
            'nested map and list',
            'list of mixed scalars',
            'int one',
            'double one',
            'negative zero',
            'null',
            'true',
            'false',
            'string with escapes',
            'string with unicode',
            'string with surrogate pair',
            'non-ascii keys',
            'key order is encoded form order',
          ]),
        );
      },
    );

    for (final testCase in cases) {
      final name = testCase['name']! as String;
      test('$name encodes to its pinned canonical string and digest', () {
        final value = testCase['value'];
        expect(zfaCanonicalJson(value), testCase['canonical']);
        expect(zfaCanonicalDigest(value), testCase['digest']);
      });
    }
  });

  group('the pinned digest is the FNV-1a of the pinned canonical string', () {
    test(
      'a digest is 16 lowercase hex characters of one canonical encoding',
      () {
        for (final testCase
            in (fixture['cases'] as List).cast<Map<String, Object?>>()) {
          final digest = zfaCanonicalDigest(testCase['value']);
          expect(digest, matches(RegExp(r'^[0-9a-f]{16}$')));
          // The digest is a pure function of the canonical string: encoding the
          // same value again cannot move it.
          expect(zfaCanonicalDigest(testCase['value']), digest);
        }
      },
    );

    test(
      'the WAL intent digest and the shared digest are the same function',
      () {
        for (final testCase
            in (fixture['cases'] as List).cast<Map<String, Object?>>()) {
          final wire = <String, Object?>{'k': testCase['value']};
          expect(
            ZfaWalJournal.computeIntentDigest(wire),
            zfaCanonicalDigest(wire),
            reason: 'fixture case "${testCase['name']}"',
          );
        }
      },
    );
  });
}
