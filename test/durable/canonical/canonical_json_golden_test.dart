import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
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

  // The fixture is JSON, so the two shapes JSON cannot carry are pinned here in
  // Dart instead: a wire-encodable value (what a Zorphy archetype's `toWire()`
  // map is) and an enum. Their names are part of the coverage contract below.
  final dartCases =
      <({String name, Object? value, String canonical, String digest})>[
        (
          name: 'zorphy wire value',
          value: const _WireProbe(),
          canonical: '{"alpha":{"a":2,"b":["fast","slow"]},"zeta":1}',
          digest: '0d50406cdb8ff784',
        ),
        (
          name: 'enum name',
          value: _Mode.fast,
          canonical: '"fast"',
          digest: 'e55bb6d4d22f3317',
        ),
      ];

  group('the golden fixture pins the canonical encoding', () {
    final cases = (fixture['cases'] as List).cast<Map<String, Object?>>();

    test(
      'the fixture is present and covers every shape the encoder handles',
      () {
        // A trimmed fixture would still pass every assertion below, so the
        // coverage of the case list is itself pinned. The Dart-side cases are
        // part of the contract: a shape is covered when either pin names it.
        expect(
          <String>{
            ...cases.map((c) => c['name']! as String),
            ...dartCases.map((c) => c.name),
          },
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
            'zorphy wire value',
            'enum name',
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

  group('the Dart-side goldens pin the Zorphy and Enum branches', () {
    for (final dartCase in dartCases) {
      test(
        '${dartCase.name} encodes to its pinned canonical string and digest',
        () {
          expect(zfaCanonicalJson(dartCase.value), dartCase.canonical);
          expect(zfaCanonicalDigest(dartCase.value), dartCase.digest);
        },
      );
    }

    test('a real archetype pins the deliberate identity break', () {
      // Every generated archetype declares BOTH `toWire()` and
      // `toJson() => toWire()`, so before the Zorphy branch this value reached
      // the `jsonEncode` fallback and kept field insertion order. It now sorts,
      // which is the break `zfaCanonicalJson`'s migration note covers: an
      // identity persisted with such a value no longer reproduces. Both
      // strings are pinned so the break stays visible: if a regeneration
      // reorders the fields this fails, and the note must be re-read.
      final checkpoint = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'taskid-0',
        taskName: 'taskname-0',
        taskVersion: 227,
        phaseName: 'phasename-0',
        phaseIndex: 743,
        status: ZfaCheckpointStatus.pending,
        wireInput: const <String, Object?>{},
        wireOutput: const <String, Object?>{},
        traceId: 'traceid-0',
      );
      const canonical =
          '{"phaseIndex":743,"phaseName":"phasename-0","status":"pending",'
          '"taskId":"taskid-0","taskName":"taskname-0","taskVersion":227,'
          '"traceId":"traceid-0","wireInput":{},"wireOutput":{}}';
      expect(zfaCanonicalJson(checkpoint), canonical);
      expect(zfaCanonicalDigest(checkpoint), '8bc96e400070df1e');
      // The pre-branch encoding, through `toJson()`: insertion order.
      expect(
        jsonEncode(checkpoint),
        '{"taskId":"taskid-0","taskName":"taskname-0","taskVersion":227,'
        '"phaseName":"phasename-0","phaseIndex":743,"status":"pending",'
        '"wireInput":{},"wireOutput":{},"traceId":"traceid-0"}',
      );
    });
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

  group('cycle and max-depth guards (zuraffa_core#642)', () {
    test('a cyclic map throws FormatException, not StackOverflowError', () {
      final cyclic = <String, Object?>{};
      cyclic['self'] = cyclic;
      expect(() => zfaCanonicalJson(cyclic), throwsFormatException);
    });

    test('a cyclic list throws FormatException, not StackOverflowError', () {
      final cyclic = <Object?>[];
      cyclic.add(cyclic);
      expect(() => zfaCanonicalJson(cyclic), throwsFormatException);
    });

    test('nesting deeper than maxDepth throws FormatException', () {
      Object? nest(int levels) {
        Object? value = 'leaf';
        for (var i = 0; i < levels; i++) {
          value = [value];
        }
        return value;
      }

      // Root sits at depth 0; a container at depth > maxDepth is refused, so
      // nest(levels) has its deepest container at depth levels-1.
      expect(
        () => zfaCanonicalJson(nest(66)),
        throwsFormatException,
      ); // 65 > 64
      expect(() => zfaCanonicalJson(nest(65)), returnsNormally); // 64 allowed
      // The explicit ceiling: maxDepth 2 allows 3 levels and refuses 4.
      expect(
        () => zfaCanonicalJson(nest(4), maxDepth: 2),
        throwsFormatException,
      );
      expect(() => zfaCanonicalJson(nest(3), maxDepth: 2), returnsNormally);
    });

    test('a map nested deeper than maxDepth throws FormatException', () {
      // Mirror of the list nest(): a Map at each level, so the Map-branch
      // depth throw (107/108) is reached, not just the List-branch one.
      Object? nestMap(int levels) {
        Object? value = 'leaf';
        for (var i = 0; i < levels; i++) {
          value = {'k': value};
        }
        return value;
      }

      // nestMap(levels) has its deepest Map at depth levels-1, so 66 refuses
      // (65 > 64) and 65 is allowed (64 == 64).
      expect(() => zfaCanonicalJson(nestMap(66)), throwsFormatException);
      expect(() => zfaCanonicalJson(nestMap(65)), returnsNormally);
    });

    test('a ZorphyWireEncodable nested deeper than maxDepth throws FormatException', () {
      // The probe itself sits at depth 65 inside 65 Maps, so the
      // ZorphyWireEncodable depth throw (163/164) fires — a cyclic probe
      // alone would only kill the cycle throw (166/167).
      Object? nestProbe(int levels) {
        Object? value = _WireProbe();
        for (var i = 0; i < levels; i++) {
          value = {'k': value};
        }
        return value;
      }

      expect(
        () => zfaCanonicalJson(nestProbe(65)),
        throwsFormatException,
      ); // probe at depth 65 > 64
    });

    test('a cyclic ZorphyWireEncodable throws FormatException, not StackOverflowError', () {
      // A non-const probe whose toWire() returns a map containing itself: the
      // probe is active on the path again, so the Zorphy cycle throw (166/167)
      // fires instead of overflowing the isolate.
      final cyclic = _CyclicWireProbe();
      expect(() => zfaCanonicalJson(cyclic), throwsFormatException);
    });

    test('a shared non-cyclic DAG reference still encodes and digests', () {
      final shared = <String, Object?>{'x': 1};
      final dag = <String, Object?>{'a': shared, 'b': shared};
      final expanded = <String, Object?>{
        'a': <String, Object?>{'x': 1},
        'b': <String, Object?>{'x': 1},
      };
      expect(zfaCanonicalJson(dag), zfaCanonicalJson(expanded));
      expect(zfaCanonicalDigest(dag), zfaCanonicalDigest(expanded));
    });
  });
}

/// A `ZorphyWireEncodable` double: what a Zorphy archetype's `toWire()` map is.
///
/// The map is deliberately not in canonical key order and nests an enum, so
/// the pin proves the encoder sorts recursively instead of trusting the map.
final class _WireProbe implements ZorphyWireEncodable {
  const _WireProbe();

  @override
  Map<String, Object?> toWire() => <String, Object?>{
    'zeta': 1,
    'alpha': <String, Object?>{
      'b': <Object?>[_Mode.fast, _Mode.slow],
      'a': 2,
    },
  };
}

/// A cyclic `ZorphyWireEncodable`: its `toWire()` map contains the probe
/// itself, so re-entering the probe while it is still active trips the cycle
/// guard (166/167) with a [FormatException], not a `StackOverflowError`.
final class _CyclicWireProbe implements ZorphyWireEncodable {
  @override
  Map<String, Object?> toWire() => <String, Object?>{'self': this};
}

/// A plain Dart enum: its persisted identity is its [Enum.name].
enum _Mode { fast, slow }
