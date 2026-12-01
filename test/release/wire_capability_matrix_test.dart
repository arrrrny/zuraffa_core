// Wire-capability matrix (ZFC-017, AGENTS.md rule 6) — issue #40.
//
// ONE table-driven contract that pins, for EVERY field kind the wire
// vocabulary recognizes, the required behavior across ALL THREE consumption
// paths this kernel owns:
//
//   * boundary codec — `ZorphyEntityDescriptor.toWire`/`fromWire`,
//   * patch envelope — `<Entity>Patch.toWire`,
//   * mock seeder    — the deterministic field defaults a generated
//                      `<Entity>MockData` must produce per kind.
//
// The kind vocabulary is NOT re-declared here: `WireKind` and the per-emitter
// `classifiedKinds` sets ship PUBLIC on `package:zorphy` (arrrrny/zorphy#316),
// and the drift gate derives the recognized set from them. Adding a classifier
// branch to a zorphy emitter therefore changes the recognized set HERE and
// fails this gate until the new kind has its full row — cross-path drift
// becomes unmergeable instead of invisible (the same fix-on-every-path rule
// the fleet pins for zorphy#215).
//
// Each cell is either:
//
//   * `EnforcedCell(contract, jsonSurvives)` — the test runs a REAL wire value
//     produced by the fixture descriptor/patch/entity below and asserts the
//     exact contract. `jsonSurvives` states whether `jsonEncode` of the wire
//     value must succeed (a transport hop); the probe asserts the hop when it
//     must, so a cell can never silently claim transport-safety.
//   * `OmittedCell(reason)` — a KNOWN divergence, documented here and not
//     enforced. An omission must name a reason (and a tracking issue when one
//     exists) so a gap can never be silent. Omissions migrate INTO enforced
//     rows in the PR that fixes them.
//
// The `matrix is complete` test fails when a kind is recognized but has no
// row, or a row names a kind nothing classifies — the fail-closed drift gate.

import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zorphy/zorphy.dart';

// ── The contract table ────────────────────────────────────────────────

/// One cell of the matrix: an enforced expectation or a documented omission.
sealed class MatrixCell {
  const MatrixCell();
}

/// A behavior the test PROVES by running a real wire value against [contract].
final class EnforcedCell extends MatrixCell {
  /// The wire form the path must produce (see [_assertWire] for the exact
  /// expectation each value drives).
  final String contract;

  /// Whether `jsonEncode` of the wire value must survive a transport hop.
  final bool jsonSurvives;

  const EnforcedCell(this.contract, {required this.jsonSurvives});
}

/// A KNOWN divergence, documented and not yet enforced.
final class OmittedCell extends MatrixCell {
  /// The tracking issue, when one exists.
  final String? issue;

  /// Why the cell is not enforced yet.
  final String reason;

  const OmittedCell({required this.reason, this.issue});
}

/// One field kind's behavior across the three paths. [kind] is the `WireKind`
/// itself, so a row can never drift from the vocabulary by a typo'd key.
final class WireRow {
  final WireKind kind;

  /// The path(s) responsible for this kind's wire behavior.
  final String responsible;

  final MatrixCell boundary;
  final MatrixCell patch;
  final MatrixCell seed;

  const WireRow({
    required this.kind,
    required this.responsible,
    required this.boundary,
    required this.patch,
    required this.seed,
  });
}

/// Every field kind the wire vocabulary recognizes, with its per-path
/// contract. The paths' contracts are the KERNEL's (the descriptor seam and
/// the patch envelope it transports), not the code generators' — where a
/// zorphy emitter side is the authority (the #313 enum-collection gaps) the
/// cell is `OmittedCell` with the tracking issue, mirroring upstream.
const List<WireRow> _matrix = <WireRow>[
  WireRow(
    kind: WireKind.string,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('instance', jsonSurvives: true),
    patch: EnforcedCell('instance', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.integer,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('instance', jsonSurvives: true),
    patch: EnforcedCell('instance', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.boolean,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('instance', jsonSurvives: true),
    patch: EnforcedCell('instance', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.doubleKind,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('instance (json int)', jsonSurvives: true),
    patch: EnforcedCell('instance (json int)', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.numKind,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('instance (num)', jsonSurvives: true),
    patch: EnforcedCell('instance (num)', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.dateTime,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('iso8601', jsonSurvives: true),
    patch: EnforcedCell('iso8601', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.duration,
    responsible: 'boundary / patch / seed',
    // No dedicated Duration wire form anywhere on the seam: the raw instance
    // is carried verbatim, which `jsonEncode` cannot transport.
    boundary: EnforcedCell('instance', jsonSurvives: false),
    patch: EnforcedCell('instance', jsonSurvives: false),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.enumeration,
    responsible: 'boundary / patch / seed',
    // The boundary codec and the patch envelope both encode an enum as its
    // NAME (the #215 fix landed on every path); the seed carries the raw
    // instance, which is not transport-safe.
    boundary: EnforcedCell('name', jsonSurvives: true),
    patch: EnforcedCell('name', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.uint8List,
    responsible: 'seed',
    boundary: OmittedCell(
      reason:
          'decoded as a plain is-test bucket upstream; no base64 '
          'boundary wire form is contracted yet',
    ),
    patch: OmittedCell(reason: 'no dedicated patch-wire form; is-test bucket'),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.uri,
    responsible: 'boundary / patch / seed',
    // The wire form is `Uri.toString()`; the seed carries the raw instance.
    boundary: EnforcedCell('string', jsonSurvives: true),
    patch: EnforcedCell('string', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.nestedEntity,
    responsible: 'boundary / patch / seed',
    // Both wire paths carry a nested entity as its `toWire()` map; the seed
    // carries the live instance.
    boundary: EnforcedCell('nested toWire()', jsonSurvives: true),
    patch: EnforcedCell('nested toWire()', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.typeParam,
    responsible: 'none on the kernel seam',
    // A generic type parameter routes through the caller-supplied codec
    // upstream (`encodeT`/`decodeT`); the kernel seam never owns it, so the
    // matrix documents the whole row as an upstream contract.
    boundary: OmittedCell(
      reason:
          'routed through the caller-supplied codec upstream '
          '(encodeT/decodeT); not a kernel-seam behavior',
    ),
    patch: OmittedCell(reason: 'generic patches carry no codec parameter'),
    seed: OmittedCell(reason: 'a generic node is skipped by the mock emitter'),
  ),
  WireRow(
    kind: WireKind.list,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('element-wise', jsonSurvives: true),
    patch: EnforcedCell('element-wise', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.stringKeyMap,
    responsible: 'boundary / patch / seed',
    boundary: EnforcedCell('entry-wise', jsonSurvives: true),
    patch: EnforcedCell('entry-wise', jsonSurvives: true),
    seed: EnforcedCell('seeded', jsonSurvives: true),
  ),
  WireRow(
    kind: WireKind.set,
    responsible: 'seed',
    // A Set has no JSON form (`jsonEncode` throws on any Set), so no wire
    // path enforces it; the seeder still produces one.
    boundary: OmittedCell(reason: 'a Set is not JSON-encodable; no wire form'),
    patch: OmittedCell(reason: 'no set-valued patch delta'),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.nonStringKeyMap,
    responsible: 'patch / seed',
    // Non-String keys are not JSON object keys, so `jsonEncode` throws; the
    // patch envelope carries the map atomically (never a transport hop).
    boundary: OmittedCell(
      reason: 'the boundary map bucket assumes String keys',
    ),
    patch: EnforcedCell('entry-wise', jsonSurvives: false),
    seed: EnforcedCell('seeded', jsonSurvives: false),
  ),
  WireRow(
    kind: WireKind.scalarCatchAll,
    responsible: 'none (structural)',
    // A structural classifier bucket, not a wire form; its concrete kinds
    // each have their own row above. It must still HAVE a row or the drift
    // gate cannot see a new catch-all sibling.
    boundary: OmittedCell(
      reason:
          'structural classifier bucket, not a wire form; its concrete '
          'kinds each have their own row',
    ),
    patch: OmittedCell(
      reason:
          'structural classifier bucket, not a wire form; its concrete '
          'kinds each have their own row',
    ),
    seed: OmittedCell(
      reason:
          'structural classifier bucket, not a wire form; its concrete '
          'kinds each have their own row',
    ),
  ),
  WireRow(
    kind: WireKind.listEnum,
    responsible: 'boundary',
    // The boundary codec emits a List<enum> element-wise as the RAW enum
    // instances (arrrrny/zorphy#313 — jsonEncode throws); the patch envelope
    // does not recurse into enum elements yet; the seeder does not seed an
    // enum element.
    boundary: EnforcedCell('raw list', jsonSurvives: false),
    patch: OmittedCell(
      issue: '#313',
      reason: 'the patch envelope does not recurse into enum elements',
    ),
    seed: OmittedCell(reason: 'an enum collection element is not seeded'),
  ),
  WireRow(
    kind: WireKind.stringKeyEnumMap,
    responsible: 'boundary',
    boundary: EnforcedCell('raw map', jsonSurvives: false),
    patch: OmittedCell(
      issue: '#313',
      reason: 'the patch envelope does not recurse into enum values',
    ),
    seed: OmittedCell(reason: 'an enum map value is not seeded'),
  ),
];

/// The fail-closed drift gate, factored out so a test can prove it fails when
/// a row is missing. A kind recognized by any emitter must have exactly one
/// row, and a row must name a kind something classifies. Kinds are compared
/// by their `matrixKey` — the exact string the vocabulary itself publishes.
void assertMatrixComplete(Iterable<WireRow> rows) {
  final covered = rows.map((r) => r.kind.matrixKey).toSet();
  if (covered.length != rows.length) {
    throw StateError('duplicate matrix rows: $covered');
  }
  final recognized = recognizedWireKindKeys;
  final unrowed = recognized.difference(covered);
  final orphaned = covered.difference(recognized);
  if (unrowed.isNotEmpty || orphaned.isNotEmpty) {
    throw StateError(
      'matrix/vocabulary drift: kinds without a row="$unrowed", '
      'rows nothing classifies="$orphaned"',
    );
  }
}

/// The contract values [assertWire] implements. The completeness test pins
/// every Enforced cell's contract against this set, so a typo'd contract
/// fails the gate instead of silently degrading into no assertion.
const Set<String> _knownContracts = <String>{
  'instance',
  'instance (json int)',
  'instance (num)',
  'iso8601',
  'name',
  'string',
  'nested toWire()',
  'entry-wise',
  'element-wise',
  'raw list',
  'raw map',
  'seeded',
};

/// The exact expectation a contract value drives against a wire value.
///
/// An unknown contract THROWS — a typo'd contract can never silently degrade
/// an Enforced cell into an assertion-free probe. [_knownContracts] is the
/// vocabulary this switch implements; the completeness test above pins every
/// Enforced cell's contract against it.
void assertWire(String contract, Object? wire, String label) {
  switch (contract) {
    case 'instance':
      expect(wire, isNotNull, reason: '$label: encode=instance');
    case 'instance (json int)':
      expect(wire, isA<double>(), reason: '$label: encode=json int as double');
    case 'instance (num)':
      expect(wire, isA<num>(), reason: '$label: encode=num (int preserved)');
    case 'iso8601':
      expect(wire, isA<String>(), reason: '$label: encode=ISO-8601 String');
      expect(
        DateTime.tryParse(wire! as String),
        isNotNull,
        reason: '$label: the string must parse as an ISO-8601 instant',
      );
    case 'name':
      expect(wire, isA<String>(), reason: '$label: encode=enum name');
      expect((wire! as String).isNotEmpty, isTrue, reason: '$label: name');
    case 'string':
      expect(wire, isA<String>(), reason: '$label: encode=String form');
    case 'nested toWire()':
    case 'entry-wise':
      expect(wire, isA<Map>(), reason: '$label: encode=Map ($contract)');
    case 'element-wise':
    case 'raw list':
      expect(wire, isA<List>(), reason: '$label: encode=List ($contract)');
    case 'raw map':
      expect(wire, isA<Map>(), reason: '$label: encode=Map (raw values)');
    case 'seeded':
      expect(wire, isNotNull, reason: '$label: seeded');
    default:
      throw StateError('unsupported wire contract "$contract" at $label');
  }
}

void main() {
  group('matrix is the contract', () {
    test('covers every field kind the vocabulary classifies (drift gate)', () {
      expect(
        () => assertMatrixComplete(_matrix),
        returnsNormally,
        reason: 'the live matrix must be complete',
      );
      expect(_matrix, hasLength(WireKind.values.length));
      expect(
        WireKind.values.map((k) => k.matrixKey).toSet(),
        recognizedWireKindKeys,
        reason: 'every WireKind must be classified by at least one emitter',
      );
    });

    test('pins all 19 kinds of the vocabulary', () {
      expect(allWireKindKeys.length, 19);
      expect(_matrix.length, 19);
    });

    test('the drift gate FAILS when a kind has no row', () {
      final missingOne = _matrix.where((r) => r.kind != WireKind.set).toList();
      expect(
        () => assertMatrixComplete(missingOne),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(WireKind.set.matrixKey),
          ),
        ),
      );
    });

    test('the drift gate FAILS when a row names nothing classified', () {
      final stray = <WireRow>[
        ..._matrix,
        const WireRow(
          kind: WireKind.string,
          responsible: 'stray duplicate',
          boundary: OmittedCell(reason: 'duplicate row probe'),
          patch: OmittedCell(reason: 'duplicate row probe'),
          seed: OmittedCell(reason: 'duplicate row probe'),
        ),
      ];
      expect(() => assertMatrixComplete(stray), throwsA(isA<StateError>()));
    });

    test('every contract value is executable (no silent cells)', () {
      for (final row in _matrix) {
        for (final (path, cell) in _cellsOf(row)) {
          if (cell is! EnforcedCell) continue;
          expect(
            _knownContracts,
            contains(cell.contract),
            reason:
                '$path/${row.kind.matrixKey}: unsupported contract '
                '"${cell.contract}" — it would degrade into no assertion',
          );
        }
      }
    });

    test('every documented omission names a reason', () {
      for (final row in _matrix) {
        for (final (path, cell) in _cellsOf(row)) {
          if (cell is! OmittedCell) continue;
          expect(
            cell.reason.trim(),
            isNotEmpty,
            reason: '$path/${row.kind} omission must say why',
          );
        }
      }
      // The #313 enum-collection gaps keep their tracking issue until the
      // patch envelope converges upstream.
      for (final kind in [WireKind.listEnum, WireKind.stringKeyEnumMap]) {
        final row = _matrix.firstWhere((r) => r.kind == kind);
        expect((row.patch as OmittedCell).issue, '#313');
      }
    });

    test('every row names the path responsible', () {
      for (final row in _matrix) {
        expect(
          row.responsible.trim(),
          isNotEmpty,
          reason: '${row.kind.matrixKey} must name its responsible path',
        );
      }
    });
  });

  group('the paths honor the matrix', () {
    final boundaryWire = MatrixProbeDescriptor.instance.toWire(
      MatrixProbe.sample(),
    );

    test('boundary codec: every Enforced cell holds on real wire values', () {
      _honorPath('boundary', (kind) => _boundaryProbe(kind, boundaryWire));
    });

    test('boundary codec: toWire → fromWire round-trips the sample entity', () {
      // The decode half of the boundary codec (`fromWire`) is exercised here,
      // not just `toWire`: a real `toWire` map fed back through `fromWire`
      // must decode to an `BoundaryOk` whose entity re-encodes to the same
      // wire map. This is what makes the file header's `toWire`/`fromWire`
      // claim true for the boundary path (and it pins the `labels` Set form
      // both halves agree on).
      final descriptor = MatrixProbeDescriptor.instance;
      final wire = descriptor.toWire(MatrixProbe.sample());
      final decoded = descriptor.fromWire(wire);
      expect(
        decoded,
        isA<BoundaryOk<MatrixProbe>>(),
        reason: 'boundary/fromWire: a real toWire map must decode cleanly',
      );
      final entity = (decoded as BoundaryOk<MatrixProbe>).value;
      expect(
        descriptor.toWire(entity),
        wire,
        reason: 'boundary/fromWire: the round-trip must be wire-stable',
      );
    });

    test('patch envelope: every Enforced cell holds on real wire values', () {
      _honorPath('patch', _patchProbe);
    });

    test('mock seeder: every Enforced cell holds on real seed values', () {
      _honorPath('seed', _seedProbe);
    });

    test('raw enum collections do not survive a transport hop', () {
      // The two 'raw' boundary cells claim jsonSurvives=false; the probes must
      // CONFIRM the failure mode rather than merely lack a hop assertion.
      for (final (contract, wire) in <(String, Object?)>[
        ('raw list', boundaryWire['tiers']),
        ('raw map', boundaryWire['tiersByName']),
        ('raw Duration instance', boundaryWire['aDuration']),
      ]) {
        expect(
          () => jsonEncode(wire),
          throwsA(isA<JsonUnsupportedObjectError>()),
          reason: '$contract must not be transport-safe',
        );
      }
    });

    test('a Set is not transport-safe (the Set rows stay omitted)', () {
      expect(
        () => jsonEncode(MatrixProbe.sample().labels),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );
    });
  });
}

/// The (path, cell) pairs of [row], in a fixed order.
List<(String, MatrixCell)> _cellsOf(WireRow row) => <(String, MatrixCell)>[
  ('boundary', row.boundary),
  ('patch', row.patch),
  ('seed', row.seed),
];

/// Runs every Enforced cell of the matrix against its [probe] value: the cell
/// drives the assertion (contract + transport hop), so mutating the table
/// changes what is proven instead of what is merely documented.
void _honorPath(String path, Object? Function(WireKind) probe) {
  for (final row in _matrix) {
    for (final (cellPath, cell) in _cellsOf(row)) {
      if (cellPath != path) continue;
      if (cell is! EnforcedCell) continue;
      final label = '$path/${row.kind.matrixKey}';
      final wire = probe(row.kind);
      expect(wire, isNotNull, reason: '$label: the probe must produce a value');
      assertWire(cell.contract, wire, label);
      if (cell.jsonSurvives) {
        expect(
          () => jsonEncode(wire),
          returnsNormally,
          reason: '$label: jsonSurvives contract',
        );
      }
    }
  }
}

// ── Boundary codec probes (descriptor.toWire of a real entity) ────────

Object? _boundaryProbe(WireKind kind, Map<String, Object?> wire) =>
    switch (kind) {
      WireKind.string => wire['id'],
      WireKind.integer => wire['anInt'],
      WireKind.boolean => wire['aBool'],
      WireKind.doubleKind => wire['aDouble'],
      WireKind.numKind => wire['aNum'],
      WireKind.dateTime => wire['aDate'],
      WireKind.duration => wire['aDuration'],
      WireKind.enumeration => wire['tier'],
      WireKind.uri => wire['aUri'],
      WireKind.nestedEntity => wire['child'],
      WireKind.list => wire['tags'],
      WireKind.stringKeyMap => wire['scores'],
      WireKind.listEnum => wire['tiers'],
      WireKind.stringKeyEnumMap => wire['tiersByName'],
      _ => throw StateError(
        'no boundary probe for enforced kind ${kind.matrixKey}',
      ),
    };

// ── Patch envelope probes (a real patch's toWire) ──────────────────────

Object? _patchProbe(WireKind kind) {
  final sample = MatrixProbe.sample();
  final changes = switch (kind) {
    WireKind.string => <String, Object?>{'id': 'p9'},
    WireKind.integer => <String, Object?>{'anInt': 8},
    WireKind.boolean => <String, Object?>{'aBool': false},
    WireKind.doubleKind => <String, Object?>{'aDouble': 2.0},
    WireKind.numKind => <String, Object?>{'aNum': 3},
    WireKind.dateTime => <String, Object?>{
      'aDate': sample.aDate.toIso8601String(),
    },
    WireKind.duration => <String, Object?>{'aDuration': sample.aDuration},
    WireKind.enumeration => <String, Object?>{'tier': ProbeTier.pro.name},
    WireKind.uri => <String, Object?>{'aUri': sample.aUri.toString()},
    WireKind.nestedEntity => <String, Object?>{
      'child': MatrixProbe.sample().child.toWire(),
    },
    WireKind.list => <String, Object?>{
      'tags': <String>['x', 'y'],
    },
    WireKind.stringKeyMap => <String, Object?>{
      'scores': <String, int>{'z': 4},
    },
    WireKind.nonStringKeyMap => <String, Object?>{
      'counts': <int, String>{9: 'nine'},
    },
    _ => throw StateError('no patch probe for enforced kind ${kind.matrixKey}'),
  };
  return MatrixProbePatch(changes).toWire()[changes.keys.single];
}

// ── Mock seeder probes (a real entity's field defaults) ────────────────

Object? _seedProbe(WireKind kind) {
  final sample = MatrixProbe.sample();
  return switch (kind) {
    WireKind.string => sample.id,
    WireKind.integer => sample.anInt,
    WireKind.boolean => sample.aBool,
    WireKind.doubleKind => sample.aDouble,
    WireKind.numKind => sample.aNum,
    WireKind.dateTime => sample.aDate,
    WireKind.duration => sample.aDuration,
    WireKind.enumeration => sample.tier,
    WireKind.uint8List => sample.bytes,
    WireKind.uri => sample.aUri,
    WireKind.nestedEntity => sample.child,
    WireKind.list => sample.tags,
    WireKind.stringKeyMap => sample.scores,
    WireKind.set => sample.labels,
    WireKind.nonStringKeyMap => sample.counts,
    _ => throw StateError('no seed probe for enforced kind ${kind.matrixKey}'),
  };
}

// ── The fixture entity (every field kind, one descriptor) ──────────────

/// A second entity the matrix fixture nests — the 'nested entity' kind.
final class ProbeChild {
  final String sku;

  const ProbeChild(this.sku);

  Map<String, Object?> toWire() => <String, Object?>{'sku': sku};
}

/// The enum the matrix fixture uses for the `enum`, `List<enum>` and
/// `Map<String, enum>` kinds.
enum ProbeTier { free, pro }

/// A test-only entity carrying EVERY field kind the wire vocabulary
/// recognizes, so the matrix can drive all three paths from real values. This
/// is a FIXTURE standing in for a generated `@ZorphyEntity`; it is never
/// exported from `zuraffa_core`.
final class MatrixProbe implements ZorphyEntityBase<String> {
  final String id;
  final int anInt;
  final bool aBool;
  final double aDouble;
  final num aNum;
  final DateTime aDate;
  final Duration aDuration;
  final ProbeTier tier;
  final Uint8List bytes;
  final Uri aUri;
  final List<String> tags;
  final Set<String> labels;
  final Map<String, int> scores;
  final Map<int, String> counts;
  final List<ProbeTier> tiers;
  final Map<String, ProbeTier> tiersByName;
  final ProbeChild child;

  const MatrixProbe({
    required this.id,
    required this.anInt,
    required this.aBool,
    required this.aDouble,
    required this.aNum,
    required this.aDate,
    required this.aDuration,
    required this.tier,
    required this.bytes,
    required this.aUri,
    required this.tags,
    required this.labels,
    required this.scores,
    required this.counts,
    required this.tiers,
    required this.tiersByName,
    required this.child,
  });

  /// The deterministic default instance — the shape a generated
  /// `<Entity>MockData.single(seed:)` would produce for this entity.
  factory MatrixProbe.sample() => MatrixProbe(
    id: 'id-0',
    anInt: 7,
    aBool: true,
    aDouble: 1.5,
    aNum: 2,
    aDate: DateTime.utc(2026, 12, 1),
    aDuration: const Duration(seconds: 90),
    tier: ProbeTier.pro,
    bytes: Uint8List.fromList(<int>[1, 2]),
    aUri: Uri.parse('https://example.dev/matrix'),
    tags: const <String>['a', 'b'],
    labels: const <String>{'l1'},
    scores: const <String, int>{'x': 1},
    counts: const <int, String>{1: 'one'},
    tiers: const <ProbeTier>[ProbeTier.pro],
    tiersByName: const <String, ProbeTier>{'t1': ProbeTier.pro},
    child: const ProbeChild('c-1'),
  );
}

/// A patch over [MatrixProbe] carrying the changed fields verbatim — the
/// envelope a generated `<Entity>Patch` renders as its wire map.
final class MatrixProbePatch implements ZorphyPatch<MatrixProbe> {
  final Map<String, Object?> changes;

  const MatrixProbePatch(this.changes);

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  MatrixProbe apply(MatrixProbe target) {
    final sample = MatrixProbe.sample();
    return MatrixProbe(
      id: (changes['id'] as String?) ?? target.id,
      anInt: (changes['anInt'] as int?) ?? target.anInt,
      aBool: (changes['aBool'] as bool?) ?? target.aBool,
      aDouble: ((changes['aDouble'] as num?)?.toDouble()) ?? target.aDouble,
      aNum: (changes['aNum'] as num?) ?? target.aNum,
      aDate:
          (changes['aDate'] is String
              ? DateTime.tryParse(changes['aDate'] as String)
              : changes['aDate'] as DateTime?) ??
          target.aDate,
      aDuration:
          (changes['aDuration'] is int
              ? Duration(microseconds: changes['aDuration'] as int)
              : changes['aDuration'] as Duration?) ??
          target.aDuration,
      tier:
          (changes['tier'] is String
              ? ProbeTier.values.firstWhere(
                  (t) => t.name == changes['tier'] as String,
                )
              : changes['tier'] as ProbeTier?) ??
          target.tier,
      bytes:
          (changes['bytes'] is String
              ? base64Decode(changes['bytes'] as String)
              : changes['bytes'] as Uint8List?) ??
          target.bytes,
      aUri:
          (changes['aUri'] is String
              ? Uri.parse(changes['aUri'] as String)
              : changes['aUri'] as Uri?) ??
          target.aUri,
      tags: (changes['tags'] as List<String>?) ?? target.tags,
      labels: (changes['labels'] as Set<String>?) ?? target.labels,
      scores: (changes['scores'] as Map<String, int>?) ?? target.scores,
      counts: (changes['counts'] as Map<int, String>?) ?? target.counts,
      tiers: (changes['tiers'] as List<ProbeTier>?) ?? target.tiers,
      tiersByName:
          (changes['tiersByName'] as Map<String, ProbeTier>?) ??
          target.tiersByName,
      child:
          (changes['child'] is Map
              ? ProbeChild(
                  ((changes['child'] as Map)['sku'] as String?) ??
                      sample.child.sku,
                )
              : changes['child'] as ProbeChild?) ??
          target.child,
    );
  }

  @override
  ZorphyPatch<MatrixProbe> compose(covariant ZorphyPatch<MatrixProbe> next) {
    final other = next as MatrixProbePatch;
    return MatrixProbePatch(<String, Object?>{...changes, ...other.changes});
  }

  @override
  ZorphyPatch<MatrixProbe> invert(MatrixProbe before) =>
      const MatrixProbePatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor for [MatrixProbe] — the shape the code
/// generator emits as `_<Entity>Descriptor`, with the wire forms the matrix's
/// boundary column contracts.
final class MatrixProbeDescriptor
    implements ZorphyEntityDescriptor<MatrixProbe> {
  const MatrixProbeDescriptor();

  static const MatrixProbeDescriptor instance = MatrixProbeDescriptor();

  static final Field<MatrixProbe, Object?> _id = Field<MatrixProbe, Object?>(
    'id',
    (entity) => entity.id,
  );

  @override
  String get typeName => 'MatrixProbe';

  @override
  Field<MatrixProbe, Object?> get principalKeyField => _id;

  @override
  List<Field<MatrixProbe, Object?>> get fields => <Field<MatrixProbe, Object?>>[
    _id,
    Field<MatrixProbe, Object?>('anInt', (e) => e.anInt),
    Field<MatrixProbe, Object?>('aBool', (e) => e.aBool),
    Field<MatrixProbe, Object?>('aDouble', (e) => e.aDouble),
    Field<MatrixProbe, Object?>('aNum', (e) => e.aNum),
    Field<MatrixProbe, Object?>('aDate', (e) => e.aDate),
    Field<MatrixProbe, Object?>('aDuration', (e) => e.aDuration),
    Field<MatrixProbe, Object?>('tier', (e) => e.tier),
    Field<MatrixProbe, Object?>('bytes', (e) => e.bytes),
    Field<MatrixProbe, Object?>('aUri', (e) => e.aUri),
    Field<MatrixProbe, Object?>('tags', (e) => e.tags),
    Field<MatrixProbe, Object?>('labels', (e) => e.labels),
    Field<MatrixProbe, Object?>('scores', (e) => e.scores),
    Field<MatrixProbe, Object?>('counts', (e) => e.counts),
    Field<MatrixProbe, Object?>('tiers', (e) => e.tiers),
    Field<MatrixProbe, Object?>('tiersByName', (e) => e.tiersByName),
    Field<MatrixProbe, Object?>('child', (e) => e.child),
  ];

  @override
  ZorphyPatch<MatrixProbe> diff(MatrixProbe previous, MatrixProbe next) =>
      MatrixProbePatch(<String, Object?>{
        'id': next.id,
        'anInt': next.anInt,
        'aBool': next.aBool,
        'aDouble': next.aDouble,
        'aNum': next.aNum,
        'aDate': next.aDate.toIso8601String(),
        'aDuration': next.aDuration,
        'tier': next.tier.name,
        'bytes': base64Encode(next.bytes),
        'aUri': next.aUri.toString(),
        'tags': next.tags,
        'labels': next.labels,
        'scores': next.scores,
        'counts': next.counts,
        'tiers': next.tiers,
        'tiersByName': next.tiersByName,
        'child': next.child.toWire(),
      });

  @override
  MatrixProbe applyPatch(MatrixProbe entity, ZorphyPatch<MatrixProbe> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(MatrixProbe entity) => <String, Object?>{
    'id': entity.id,
    'anInt': entity.anInt,
    'aBool': entity.aBool,
    'aDouble': entity.aDouble,
    'aNum': entity.aNum,
    'aDate': entity.aDate.toIso8601String(),
    'aDuration': entity.aDuration,
    'tier': entity.tier.name,
    'bytes': base64Encode(entity.bytes),
    'aUri': entity.aUri.toString(),
    'tags': List<String>.of(entity.tags),
    'labels': Set<String>.of(entity.labels),
    'scores': Map<String, int>.of(entity.scores),
    'counts': Map<int, String>.of(entity.counts),
    'tiers': List<ProbeTier>.of(entity.tiers),
    'tiersByName': Map<String, ProbeTier>.of(entity.tiersByName),
    'child': entity.child.toWire(),
  };

  @override
  ZorphyBoundaryResult<MatrixProbe> fromWire(Map<String, Object?> raw) {
    final violations = <FieldViolation>[];
    final id = raw['id'];
    final anInt = raw['anInt'];
    final aBool = raw['aBool'];
    final aDouble = raw['aDouble'];
    final aNum = raw['aNum'];
    final aDate = raw['aDate'] is String
        ? DateTime.tryParse(raw['aDate'] as String)
        : null;
    final aDuration = raw['aDuration'];
    final tierName = raw['tier'];
    final bytesRaw = raw['bytes'];
    final aUri = raw['aUri'];
    final tags = raw['tags'];
    final labels = raw['labels'];
    final scores = raw['scores'];
    final counts = raw['counts'];
    final tiers = raw['tiers'];
    final tiersByName = raw['tiersByName'];
    final childRaw = raw['child'];

    void violation(String path, String expected, Object? actual) => violations
        .add(FieldViolation(path: path, expected: expected, actual: '$actual'));

    if (id is! String) violation('/id', 'String', id);
    if (anInt is! int) violation('/anInt', 'int', anInt);
    if (aBool is! bool) violation('/aBool', 'bool', aBool);
    if (aDouble is! num) violation('/aDouble', 'double', aDouble);
    if (aNum is! num) violation('/aNum', 'num', aNum);
    if (aDate == null) violation('/aDate', 'ISO-8601 String', raw['aDate']);
    if (aDuration is! Duration && aDuration is! int) {
      violation('/aDuration', 'Duration|int', aDuration);
    }
    final tier = ProbeTier.values.where((t) => t.name == tierName).firstOrNull;
    if (tier == null) violation('/tier', 'ProbeTier name', tierName);
    final bytes = bytesRaw is String ? base64Decode(bytesRaw) : null;
    if (bytes == null) violation('/bytes', 'base64 String', bytesRaw);
    final uri = aUri is String ? Uri.tryParse(aUri) : null;
    if (uri == null) violation('/aUri', 'String', aUri);
    if (tags is! List<String>) violation('/tags', 'List<String>', tags);
    if (labels is! Set<String>) violation('/labels', 'Set<String>', labels);
    if (scores is! Map<String, int>) violation('/scores', 'Map', scores);
    if (counts is! Map) violation('/counts', 'Map<int, String>', counts);
    if (tiers is! List) violation('/tiers', 'List<ProbeTier>', tiers);
    if (tiersByName is! Map) {
      violation('/tiersByName', 'Map<String, ProbeTier>', tiersByName);
    }
    if (childRaw is! Map) violation('/child', 'Map', childRaw);

    if (violations.isNotEmpty) {
      return BoundaryErr<MatrixProbe>(
        targetType: 'MatrixProbe',
        violations: violations,
      );
    }
    return BoundaryOk<MatrixProbe>(
      MatrixProbe(
        id: id! as String,
        anInt: anInt! as int,
        aBool: aBool! as bool,
        aDouble: (aDouble! as num).toDouble(),
        aNum: aNum! as num,
        aDate: aDate!,
        aDuration: aDuration is int
            ? Duration(microseconds: aDuration)
            : aDuration! as Duration,
        tier: tier!,
        bytes: bytes!,
        aUri: uri!,
        tags: List<String>.from(tags as List),
        labels: Set<String>.from((labels as Set).cast<String>()),
        scores: (scores! as Map<String, int>).cast<String, int>(),
        counts: (counts! as Map).cast<int, String>(),
        tiers: List<ProbeTier>.from((tiers as List).cast<ProbeTier>()),
        tiersByName: (tiersByName! as Map).cast<String, ProbeTier>(),
        child: ProbeChild((childRaw! as Map)['sku'] as String),
      ),
    );
  }

  @override
  Object principalKeyOf(MatrixProbe entity) => entity.id;

  @override
  Field<MatrixProbe, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<MatrixProbe> a,
    ZorphyPatch<MatrixProbe> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<MatrixProbe> composePatches(
    ZorphyPatch<MatrixProbe> base,
    ZorphyPatch<MatrixProbe> next,
  ) => base.compose(next);
}
