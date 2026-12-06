// Wire-capability matrix (AGENTS.md rule 6 / ZFC-017).
//
// ONE table-driven contract that pins, for EVERY field kind the IR recognizes,
// the required behavior across ALL THREE consumption paths a generated field
// kind flows through:
//
//   * boundary codec  — `ZfaCodec<T>` + `asyncSliceFromWire` (the trust
//                       boundary every wire payload is decoded at),
//   * patch envelope   — `ZorphyPatchWire` field readers (the helpers a
//                       generated `<Entity>Patch.fromWire` calls),
//   * mock seeder      — a REPRESENTATIVE sample of the seed value a generated
//                       `<Name>MockData` fixture produces, asserted to be a
//                       non-null value of the field's runtime type. This column
//                       is a representative-sample contract, NOT a runtime
//                       probe of zorphy's seeder: `MockFixtureEmitter` is an
//                       emitter that emits Dart SOURCE, is not exported from
//                       `zorphy.dart`, and exposes no runtime "seed this field"
//                       entry point. The seeder's KIND COVERAGE is pinned by
//                       the drift gate below (derived from `seedClassifiedKinds`
//                       via `recognizedWireKindKeys`), so a new seedable kind
//                       still fails closed until it gains a row here.
//
// The table below IS the contract; each row names the emitter responsible. A
// single-path fix (e.g. zorphy#215, where enum encode/decode landed on the
// patch path only) now mechanically fails a row here until every affected path
// is updated, so cross-emitter drift becomes unmergeable instead of invisible.
//
// Each cell is either:
//
//   * `Enforced(...)` — the test runs zuraffa_core's REAL runtime for that path
//     and asserts the encode wire form, the `jsonEncode`/`jsonDecode` transport
//     outcome, and the decode resolution / violation-not-throw behavior.
//   * `Omitted(issue, reason)` — a KNOWN divergence, documented here and not
//     yet enforced. An omission MUST name a reason, and a tracking issue when
//     one exists, so a gap can never be silent.
//
// The `matrix is complete` test fails when a kind is recognized by an emitter
// but has no row — that is the drift gate that forces a new field kind to add
// its full row before the emitter that uses it merges. The recognized set is
// DERIVED from the emitters' own `classifiedKinds` surfaces (zorphy's
// `wire_kind.dart`), never a second hand-written literal.

@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy/zorphy.dart';

// ── The contract table ────────────────────────────────────────────────

/// One cell of the matrix: an enforced expectation or a documented omission.
sealed class Cell {
  const Cell();
}

/// A behavior the test PROVES by running zuraffa_core's real runtime.
///
/// All three fields are EXECUTABLE: every [Enforced] encode is exercised by
/// the runtime `_expectWireForm` in its path's probe (an unrecognized encode
/// throws there), [decode] is guarded by the executed `_checkDecodeContract`,
/// and [jsonSurvives] decides whether a `jsonDecode(jsonEncode(…))` transport
/// hop is exercised. Mutating any field therefore fails closed instead of being
/// inert documentation. The boundary and patch cells run the real runtime
/// end-to-end (encode wire form, transport hop, decode resolution); the seed
/// cell is a representative-sample contract (see the file header).
final class Enforced extends Cell {
  /// The exact wire form the encoder must produce (e.g. `ISO-8601 String`,
  /// `name`, `instance`, `element-wise`).
  final String encode;

  /// Whether `jsonEncode(toWire())` must survive a transport hop.
  final bool jsonSurvives;

  /// How decode resolves the value (`by name`, `by value`, `is-test`, …).
  final String decode;

  const Enforced({
    required this.encode,
    required this.jsonSurvives,
    required this.decode,
  });
}

/// A KNOWN divergence, documented and not yet enforced.
final class Omitted extends Cell {
  /// The tracking issue, when one exists.
  final String? issue;

  /// Why the cell is not enforced yet.
  final String reason;

  const Omitted({this.issue, required this.reason});
}

/// One field kind's behavior across the three paths.
final class WireRow {
  /// The field kind as the IR spells it — EXACTLY a `WireKind.matrixKey`.
  final String kind;

  /// The emitter(s) responsible for this kind's wire behavior.
  final String responsible;

  final Cell boundary;
  final Cell patch;
  final Cell seed;

  const WireRow({
    required this.kind,
    required this.responsible,
    required this.boundary,
    required this.patch,
    required this.seed,
  });
}

/// Asserts a cell's `decode` contract is a label the matrix recognizes.
///
/// The decode label is descriptive metadata — the real decode runs per-kind
/// through `ZfaCodec` / `ZorphyPatchWire` in the boundary/patch probes, which
/// never read this string — so this EXECUTED membership check is its single
/// guard. An unrecognized label throws, so a typo'd cell fails closed instead
/// of degrading into inert documentation. Encode contracts need no parallel
/// guard here: every [Enforced] encode is exercised at runtime by
/// `_expectWireForm` in its path's probe, which throws on an unknown contract.
void _checkDecodeContract(String decode, String label) {
  switch (decode) {
    case 'is-test':
    case 'by name':
    case 'by value':
    case 'asDouble (int→double)':
    case 'asNum (int preserved)':
    case 'ISO-8601 parse (violation on mismatch)':
    case 'asDateTime (violation on mismatch)':
    case 'enumByName (violation on mismatch)':
    case 'recursive fromWire (re-pathed violations)':
    case 'patch fromWire (re-pathed violations)':
    case 'decodeT(raw)':
    case 'element-wise (re-pathed violations)':
    case 'entry-wise (re-pathed violations)':
    case 'n/a':
      return;
    default:
      throw StateError('unsupported decode contract "$decode" for $label');
  }
}

/// Every field kind the IR recognizes, with its per-path contract.
///
/// The classification is MEASURED from the emitters on zorphy 3.0.0-dev.10
/// (`wire_kind.dart`): the boundary `_Shape` buckets, the patch
/// `ZorphyPatchWire` helpers, and the mock `_defaultSeedValue` switch. Where an
/// emitter does not classify a kind the cell is `Omitted` with the reason —
/// never a silent `Enforced` that would enshrine a gap as the contract.
const _matrix = <WireRow>[
  WireRow(
    kind: 'String',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'instance',
      jsonSurvives: true,
      decode: 'is-test',
    ),
    patch: Enforced(encode: 'instance', jsonSurvives: true, decode: 'is-test'),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'int',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'instance',
      jsonSurvives: true,
      decode: 'is-test',
    ),
    patch: Enforced(encode: 'instance', jsonSurvives: true, decode: 'is-test'),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'bool',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'instance',
      jsonSurvives: true,
      decode: 'is-test',
    ),
    patch: Enforced(encode: 'instance', jsonSurvives: true, decode: 'is-test'),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'double',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'instance (JSON int widens)',
      jsonSurvives: true,
      decode: 'asDouble (int→double)',
    ),
    patch: Enforced(
      encode: 'instance (JSON int widens)',
      jsonSurvives: true,
      decode: 'asDouble (int→double)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'num',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    // The boundary codec widens a `num` via `toDouble()` on encode but the
    // patch reader keeps an int (`asNum`) — an asymmetric pair with no single
    // stable wire form to pin on the boundary side yet. The patch path's
    // `asNum` IS clean and enforced.
    boundary: Omitted(
      reason:
          'boundary encode widens num via toDouble() but decode keeps int '
          '(asNum) — asymmetric, no stable wire form to pin',
    ),
    patch: Enforced(
      encode: 'instance',
      jsonSurvives: true,
      decode: 'asNum (int preserved)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'DateTime',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'ISO-8601 String',
      jsonSurvives: true,
      decode: 'ISO-8601 parse (violation on mismatch)',
    ),
    patch: Enforced(
      encode: 'ISO-8601 String',
      jsonSurvives: true,
      decode: 'asDateTime (violation on mismatch)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'Duration',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    // No dedicated boundary/patch wire form: a Duration is a scalar `is`-test
    // and encodes as a raw instance, which `jsonEncode` cannot survive. The
    // mock seeder DOES seed it, so that cell is enforced.
    boundary: Omitted(
      reason:
          'scalar is-test bucket; raw Duration instance is not '
          'JSON-encodable (no ISO/seconds wire form)',
    ),
    patch: Omitted(
      reason:
          'scalar is-test bucket; raw Duration instance is not '
          'JSON-encodable (no wire form)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'enum',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'name',
      jsonSurvives: true,
      decode: 'enumByName (violation on mismatch)',
    ),
    patch: Enforced(
      encode: 'name',
      jsonSurvives: true,
      decode: 'enumByName (violation on mismatch)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'Uint8List',
    responsible: 'ZfaCodec boundary / MockData',
    boundary: Omitted(
      reason: 'decoded as a plain `is`-test bucket; no base64 wire form',
    ),
    patch: Omitted(reason: 'no dedicated patch-wire form; is-test bucket'),
    seed: Omitted(reason: 'unseedable bucket; no element seed'),
  ),
  WireRow(
    kind: 'Uri',
    responsible: 'ZfaCodec boundary / MockData',
    boundary: Omitted(
      reason: 'decoded as a plain `is`-test bucket; no string wire form',
    ),
    patch: Omitted(reason: 'no dedicated patch-wire form; is-test bucket'),
    seed: Omitted(reason: 'unseedable bucket; no seed'),
  ),
  WireRow(
    kind: 'nested entity',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'nested toWire()',
      jsonSurvives: true,
      decode: 'recursive fromWire (re-pathed violations)',
    ),
    patch: Omitted(
      reason:
          'v3 patch carries an atomic live nested instance; nested toWire/'
          'fromWire transport is not implemented yet',
    ),
    seed: Omitted(
      reason:
          'MockData does not construct a nested entity; only scalars and '
          'collections of seedable elements are seeded',
    ),
  ),
  WireRow(
    kind: 'ZorphyPatch<T>',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire',
    boundary: Enforced(
      encode: 'patch toWire()',
      jsonSurvives: true,
      decode: 'patch fromWire (re-pathed violations)',
    ),
    patch: Omitted(
      reason:
          'the patch envelope emitter has no delta for a ZorphyPatch<T>-typed '
          'field; the boundary codec owns the whole wire contract (issue #600)',
    ),
    seed: Omitted(
      reason:
          'MockData does not construct a patch; only scalars and collections '
          'of seedable elements are seeded',
    ),
  ),
  WireRow(
    kind: 'generic type param (T)',
    responsible: 'ZfaCodec boundary / MockData',
    boundary: Enforced(
      encode: 'encodeT(value)',
      jsonSurvives: true,
      decode: 'decodeT(raw)',
    ),
    patch: Omitted(reason: 'generic patches carry no codec parameter yet'),
    seed: Omitted(reason: 'a generic node is skipped by the mock emitter'),
  ),
  WireRow(
    kind: 'List<T>',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'element-wise',
      jsonSurvives: true,
      decode: 'element-wise (re-pathed violations)',
    ),
    patch: Enforced(
      encode: 'element-wise',
      jsonSurvives: true,
      decode: 'element-wise (re-pathed violations)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'Map<String, V>',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    boundary: Enforced(
      encode: 'entry-wise',
      jsonSurvives: true,
      decode: 'entry-wise (re-pathed violations)',
    ),
    patch: Enforced(
      encode: 'entry-wise',
      jsonSurvives: true,
      decode: 'entry-wise (re-pathed violations)',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'Set<T>',
    responsible: 'MockData',
    // The mock seeder explicitly seeds `Set<T>` with one element; the boundary
    // classifier has no `Set` bucket (falls through to its scalar is-test) and
    // the patch emitter has no set delta. Seed is the only enforced cell.
    boundary: Omitted(
      reason:
          'boundary `_Shape` classifier has no Set bucket; a Set<T> field '
          'falls through to the scalar is-test bucket',
    ),
    patch: Omitted(reason: 'no set-valued patch delta; scalar is-test bucket'),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'Map<K, V> (non-String key)',
    responsible: 'ZorphyPatchWire / MockData',
    // The mock seeder handles the non-String-key example. The boundary
    // `_Shape.map` bucket assumes String keys, and the v3 patch carries the map
    // atomically (JSON transport stringifies non-String keys), so both stay
    // omissions.
    boundary: Omitted(
      reason:
          'boundary `_Shape.map` assumes String keys; non-String-key maps '
          'are not decoded entry-wise by the boundary codec',
    ),
    patch: Omitted(
      reason:
          'v3 patch carries an atomic Map<K, V>; JSON transport stringifies '
          'non-String keys and typed decode is not supported yet',
    ),
    seed: Enforced(encode: 'seeded', jsonSurvives: true, decode: 'n/a'),
  ),
  WireRow(
    kind: 'scalar catch-all',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire / MockData',
    // The boundary and patch classifiers are total via an open-ended scalar
    // is-test branch (String/int/bool/enum/Duration/Uint8List/Uri/…). The kind
    // is a structural classification, not a wire form, so no path can enforce
    // an exact encode/decode cell against it — but it MUST have a row or the
    // drift gate cannot see a new catch-all sibling.
    boundary: Omitted(
      reason:
          'structural classifier bucket, not a wire form; its concrete kinds '
          'each have their own row',
    ),
    patch: Omitted(
      reason:
          'structural classifier bucket, not a wire form; its concrete kinds '
          'each have their own row',
    ),
    seed: Omitted(
      reason:
          'structural classifier bucket, not a wire form; its concrete kinds '
          'each have their own row',
    ),
  ),
  WireRow(
    kind: 'List<enum>',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire',
    boundary: Enforced(
      encode: 'element-wise',
      jsonSurvives: true,
      decode: 'element-wise (re-pathed violations)',
    ),
    patch: Omitted(
      issue: '#313',
      reason:
          'patch element-wise conversion does not recurse into enum elements; '
          'List<AccountTier> still contains raw enums and jsonEncode throws',
    ),
    seed: Omitted(reason: 'an enum collection element is not seeded'),
  ),
  WireRow(
    kind: 'Map<String, enum>',
    responsible: 'ZfaCodec boundary / ZorphyPatchWire',
    boundary: Enforced(
      encode: 'entry-wise',
      jsonSurvives: true,
      decode: 'entry-wise (re-pathed violations)',
    ),
    patch: Omitted(
      issue: '#313',
      reason:
          'patch entry-wise conversion does not recurse into enum values; '
          'Map<String, AccountTier> still contains raw enums and jsonEncode throws',
    ),
    seed: Omitted(reason: 'an enum map value is not seeded'),
  ),
];

/// The authoritative set of field kinds the emitters classify — DERIVED from
/// the emitters' own `classifiedKinds` surfaces (zorphy `wire_kind.dart`), not
/// a second hand-written literal. The `matrix is complete` gate asserts
/// [_matrix] covers EXACTLY this set, so a kind added to an emitter without a
/// row (or a row naming a kind no emitter classifies) fails CI.
Set<String> get _recognizedKinds => recognizedWireKindKeys;

/// The completeness check, factored out so a test can prove it fails when an
/// emitter classification has no matrix row (the drift gate's contract).
void _assertMatrixComplete(List<WireRow> rows, Set<String> recognized) {
  final covered = rows.map((r) => r.kind).toSet();
  if (covered.length != rows.length) {
    throw StateError('duplicate matrix rows: $covered');
  }
  final unrowed = recognized.difference(covered);
  final orphaned = covered.difference(recognized);
  if (unrowed.isNotEmpty || orphaned.isNotEmpty) {
    throw StateError(
      'matrix/emitter drift: kinds without a row=$unrowed, '
      'rows no emitter classifies=$orphaned',
    );
  }
}

/// The kinds whose [pick] cell is [Enforced] — the set a path's probe must
/// exercise.
Set<String> _enforcedKinds(Cell Function(WireRow) pick) =>
    _matrix.where((r) => pick(r) is Enforced).map((r) => r.kind).toSet();

/// Asserts an actual wire [value] against an [Enforced] cell's `encode`
/// contract — the single runtime authority for encode contracts (an unknown
/// contract throws here, so every Enforced encode is fail-closed via its
/// path's probe).
void _expectWireForm(Enforced cell, Object? wire, String label) {
  switch (cell.encode) {
    case 'instance':
      expect(wire, isNotNull, reason: '$label: encode=instance');
    case 'instance (JSON int widens)':
      expect(
        wire is int || wire is double,
        isTrue,
        reason: '$label: encode=number (int widens to double)',
      );
    case 'ISO-8601 String':
      expect(wire, isA<String>(), reason: '$label: encode=ISO-8601 String');
      expect(DateTime.tryParse(wire as String), isNotNull);
    case 'name':
      expect(wire, isA<String>(), reason: '$label: encode=name');
    case 'element-wise':
      expect(wire, isA<List<Object?>>(), reason: '$label: encode=element-wise');
    case 'entry-wise':
      expect(
        wire,
        isA<Map<Object?, Object?>>(),
        reason: '$label: encode=entry-wise',
      );
    case 'nested toWire()':
      expect(
        wire,
        isA<Map<Object?, Object?>>(),
        reason: '$label: encode=nested toWire()',
      );
    case 'patch toWire()':
      expect(
        wire,
        isA<Map<Object?, Object?>>(),
        reason: '$label: encode=patch toWire()',
      );
    case 'encodeT(value)':
      expect(
        wire,
        isA<Map<Object?, Object?>>(),
        reason: '$label: encode=encodeT',
      );
    case 'seeded':
      expect(wire, isNotNull, reason: '$label: encode=seeded');
    default:
      throw StateError(
        'unsupported encode contract "${cell.encode}" at $label',
      );
  }
}

// ── Fixtures the probes exercise ──────────────────────────────────────

/// A test-only enum standing in for a generated enum field.
enum AccountTier { free, pro, enterprise }

/// A test-only nested entity standing in for a generated `@ZorphyEntity`.
final class Child {
  final String sku;
  final double price;

  const Child({required this.sku, required this.price});

  Map<String, Object?> toWire() => <String, Object?>{
    'sku': sku,
    'price': price,
  };

  @override
  bool operator ==(Object other) =>
      other is Child && other.sku == sku && other.price == price;

  @override
  int get hashCode => Object.hash(sku, price);

  @override
  String toString() => 'Child($sku, $price)';
}

/// A test-only patch standing in for a generated `<Entity>Patch`, carrying a
/// `ZorphyPatch<Invoice>`-typed field through the boundary contract the
/// `ZorphyPatch<T>` row enforces (issue #600).
final class Invoice {
  final String id;
  final int cents;

  const Invoice({required this.id, required this.cents});

  Map<String, Object?> toWire() => <String, Object?>{'id': id, 'cents': cents};

  @override
  bool operator ==(Object other) =>
      other is Invoice && other.id == id && other.cents == cents;

  @override
  int get hashCode => Object.hash(id, cents);

  @override
  String toString() => 'Invoice($id, $cents)';
}

final class InvoicePatch implements ZorphyPatch<Invoice> {
  InvoicePatch({
    this.id = const PatchValue<String>.unchanged(),
    this.cents = const PatchValue<int>.unchanged(),
  });

  final PatchValue<String> id;
  final PatchValue<int> cents;

  InvoicePatch withId(String value) =>
      InvoicePatch(id: PatchValue.set(value), cents: cents);

  InvoicePatch withCents(int value) =>
      InvoicePatch(id: id, cents: PatchValue.set(value));

  @override
  bool get isEmpty => !id.isSet && !cents.isSet;

  @override
  bool get isNotEmpty => id.isSet || cents.isSet;

  @override
  Invoice apply(Invoice target) => Invoice(
    id: id.isSet ? id.valueOrNull! : target.id,
    cents: cents.isSet ? cents.valueOrNull! : target.cents,
  );

  @override
  ZorphyPatch<Invoice> compose(covariant ZorphyPatch<Invoice> next) {
    final other = next as InvoicePatch;
    return InvoicePatch(
      id: other.id.isSet ? other.id : id,
      cents: other.cents.isSet ? other.cents : cents,
    );
  }

  @override
  ZorphyPatch<Invoice> invert(Invoice before) => InvoicePatch(
    id: id.isSet ? PatchValue.set(before.id) : const PatchValue.unchanged(),
    cents: cents.isSet
        ? PatchValue.set(before.cents)
        : const PatchValue.unchanged(),
  );

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (id.isSet) wire['id'] = id.valueOrNull;
    if (cents.isSet) wire['cents'] = cents.valueOrNull;
    return wire;
  }

  /// The generated fromWire shape: ops read through `ZorphyPatchWire.opsOf`
  /// (bare `toWire()` map or full envelope), re-pathed violations, and a
  /// typed `BoundaryOk`/`BoundaryErr` answer.
  static ZorphyBoundaryResult<InvoicePatch> fromWire(Map<String, Object?> raw) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    PatchValue<int>? centsValue;
    if (ops != null) {
      idValue = (() {
        final key = ops.containsKey('id') ? 'id' : null;
        if (key == null) return null;
        final decoded = ZorphyPatchWire.as<String>(
          ops[key],
          '$prefix/id',
          violations,
        );
        return decoded == null ? null : PatchValue<String>.set(decoded);
      })();
      centsValue = (() {
        final key = ops.containsKey('cents') ? 'cents' : null;
        if (key == null) return null;
        final decoded = ZorphyPatchWire.as<int>(
          ops[key],
          '$prefix/cents',
          violations,
        );
        return decoded == null ? null : PatchValue<int>.set(decoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<InvoicePatch>(
        targetType: 'InvoicePatch',
        violations: violations,
      );
    }
    return BoundaryOk<InvoicePatch>(
      InvoicePatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        cents: centsValue ?? const PatchValue<int>.unchanged(),
      ),
    );
  }
}

ZorphyBoundaryResult<Object?> _okOrErr(
  Object? value,
  String target,
  List<FieldViolation> violations,
) => violations.isEmpty
    ? BoundaryOk<Object?>(value)
    : BoundaryErr<Object?>(targetType: target, violations: violations);

/// A `ZfaCodec<Object?>` for a scalar read through `ZorphyPatchWire.as<V>`.
ZfaCodec<Object?> _scalarCodec<V>(String path, String target) =>
    ZfaCodec<Object?>(
      encode: (value) => value,
      decode: (raw) {
        final violations = <FieldViolation>[];
        final value = ZorphyPatchWire.as<V>(raw, path, violations);
        return _okOrErr(value, target, violations);
      },
    );

/// The per-kind boundary codec a kind's Enforced boundary cell round-trips.
ZfaCodec<Object?> _boundaryCodec(String kind) {
  switch (kind) {
    case 'String':
      return _scalarCodec<String>('/s', 'String');
    case 'int':
      return _scalarCodec<int>('/i', 'int');
    case 'bool':
      return _scalarCodec<bool>('/b', 'bool');
    case 'double':
      return ZfaCodec<Object?>(
        encode: (value) => value,
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.asDouble(raw, '/d', violations);
          return _okOrErr(value, 'double', violations);
        },
      );
    case 'DateTime':
      return ZfaCodec<Object?>(
        encode: (value) => (value as DateTime).toIso8601String(),
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.asDateTime(raw, '/t', violations);
          return _okOrErr(value, 'DateTime', violations);
        },
      );
    case 'enum':
      return ZfaCodec<Object?>(
        encode: (value) => (value as AccountTier).name,
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.enumByName(
            AccountTier.values,
            raw,
            '/tier',
            violations,
          );
          return _okOrErr(value, 'AccountTier', violations);
        },
      );
    case 'nested entity':
      return ZfaCodec<Object?>(
        encode: (value) => (value as Child).toWire(),
        decode: (raw) {
          final violations = <FieldViolation>[];
          final map = ZorphyPatchWire.asObject(raw, '/child', violations);
          if (map == null) {
            return _okOrErr(null, 'Child', violations);
          }
          final sku = ZorphyPatchWire.as<String>(
            map['sku'],
            '/child/sku',
            violations,
          );
          final price = ZorphyPatchWire.asDouble(
            map['price'],
            '/child/price',
            violations,
          );
          if (violations.isNotEmpty) {
            return _okOrErr(null, 'Child', violations);
          }
          return BoundaryOk<Object?>(Child(sku: sku!, price: price!));
        },
      );
    case 'patch fromWire (re-pathed violations)' || 'ZorphyPatch<T>':
      return ZfaCodec<Object?>(
        encode: (value) => (value as InvoicePatch).toWire(),
        decode: (raw) {
          final violations = <FieldViolation>[];
          final map = ZorphyPatchWire.asObject(raw, '/invoice', violations);
          if (map == null) {
            return _okOrErr(null, 'InvoicePatch', violations);
          }
          final decoded = InvoicePatch.fromWire(map);
          if (decoded is BoundaryErr<InvoicePatch>) {
            for (final v in decoded.violations) {
              violations.add(
                FieldViolation(
                  path: '/invoice${v.path}',
                  expected: v.expected,
                  actual: v.actual,
                ),
              );
            }
            return _okOrErr(null, 'InvoicePatch', violations);
          }
          return _okOrErr(decoded.valueOrNull, 'InvoicePatch', violations);
        },
      );
    case 'generic type param (T)':
      return ZfaCodec<Object?>(
        encode: (value) => <String, Object?>{'n': value},
        decode: (raw) {
          final violations = <FieldViolation>[];
          final map = ZorphyPatchWire.asObject(raw, '/item', violations);
          if (map == null) {
            return _okOrErr(null, 'Box<int>', violations);
          }
          final n = ZorphyPatchWire.as<int>(map['n'], '/item/n', violations);
          return _okOrErr(n, 'Box<int>', violations);
        },
      );
    case 'List<T>':
      return ZfaCodec<Object?>(
        encode: (value) => value,
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.listValue<String>(
            raw,
            '/tags',
            violations,
            (element, path, vs) =>
                ZorphyPatchWire.as<String>(element, path, vs),
          );
          return _okOrErr(value, 'List<String>', violations);
        },
      );
    case 'List<enum>':
      return ZfaCodec<Object?>(
        encode: (value) => (value as List<Object?>)
            .map((e) => (e as AccountTier).name)
            .toList(),
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.listValue<AccountTier>(
            raw,
            '/tiers',
            violations,
            (element, path, vs) => ZorphyPatchWire.enumByName(
              AccountTier.values,
              element,
              path,
              vs,
            ),
          );
          return _okOrErr(value, 'List<AccountTier>', violations);
        },
      );
    case 'Map<String, V>':
      return ZfaCodec<Object?>(
        encode: (value) => value,
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.mapValue<String, int>(
            raw,
            '/scores',
            violations,
            decodeKey: ZorphyPatchWire.stringKey,
            decodeValue: (element, path, vs) =>
                ZorphyPatchWire.as<int>(element, path, vs),
          );
          return _okOrErr(value, 'Map<String, int>', violations);
        },
      );
    case 'Map<String, enum>':
      return ZfaCodec<Object?>(
        encode: (value) => (value as Map<Object?, Object?>).map(
          (key, element) =>
              MapEntry<Object?, Object?>(key, (element as AccountTier).name),
        ),
        decode: (raw) {
          final violations = <FieldViolation>[];
          final value = ZorphyPatchWire.mapValue<String, AccountTier>(
            raw,
            '/labels',
            violations,
            decodeKey: ZorphyPatchWire.stringKey,
            decodeValue: (element, path, vs) => ZorphyPatchWire.enumByName(
              AccountTier.values,
              element,
              path,
              vs,
            ),
          );
          return _okOrErr(value, 'Map<String, AccountTier>', violations);
        },
      );
    default:
      throw StateError('no boundary codec for enforced kind $kind');
  }
}

/// A representative typed sample per enforced boundary kind.
Object? _boundarySample(String kind) {
  switch (kind) {
    case 'String':
      return 'hello';
    case 'int':
      return 7;
    case 'bool':
      return true;
    case 'double':
      return 1.0;
    case 'DateTime':
      return DateTime.utc(2026, 11, 23);
    case 'enum':
      return AccountTier.pro;
    case 'nested entity':
      return const Child(sku: 'sku-1', price: 9.5);
    case 'ZorphyPatch<T>':
      return InvoicePatch(
        id: PatchValue.set('inv-1'),
        cents: PatchValue.set(4200),
      );
    case 'generic type param (T)':
      return 41;
    case 'List<T>':
      return <Object?>['a', 'b'];
    case 'List<enum>':
      return <Object?>[AccountTier.free, AccountTier.enterprise];
    case 'Map<String, V>':
      return <String, Object?>{'x': 1, 'y': 2};
    case 'Map<String, enum>':
      return <String, Object?>{'primary': AccountTier.pro};
    default:
      throw StateError('no boundary sample for enforced kind $kind');
  }
}

/// A REPRESENTATIVE typed seed per enforced seed kind.
///
/// This is a representative-sample contract, not a runtime probe of zorphy's
/// seeder (which is an unexported source emitter with no runtime entry point):
/// it pins the SHAPE a generated fixture's seed value takes for each kind. The
/// seeder's kind COVERAGE is enforced separately by the drift gate, derived
/// from `seedClassifiedKinds`.
Object? _seedSample(String kind) {
  switch (kind) {
    case 'String':
      return 'seed';
    case 'int':
      return 1;
    case 'bool':
      return true;
    case 'double':
      return 1.0;
    case 'num':
      return 1;
    case 'DateTime':
      return DateTime.utc(2026, 1, 1);
    case 'Duration':
      return const Duration(seconds: 1);
    case 'enum':
      return AccountTier.free;
    case 'List<T>':
      return <Object?>['a'];
    case 'Map<String, V>':
      return <String, Object?>{'k': 1};
    case 'Set<T>':
      return <Object?>{'a'};
    case 'Map<K, V> (non-String key)':
      return <int, int>{1: 1};
    default:
      throw StateError('no seed sample for enforced kind $kind');
  }
}

void main() {
  group('matrix is the contract', () {
    test('covers every field kind the emitters classify (drift gate)', () {
      expect(
        () => _assertMatrixComplete(_matrix, _recognizedKinds),
        returnsNormally,
        reason: 'the live matrix must be complete',
      );
      // The expected set is derived from the emitters themselves: every
      // WireKind value is exposed by at least one classifiedKinds surface.
      expect(
        WireKind.values.map((k) => k.matrixKey).toSet(),
        _recognizedKinds,
        reason: 'every WireKind must be classified by at least one emitter',
      );
      expect(
        <Set<String>>[
          boundaryClassifiedKinds.map((k) => k.matrixKey).toSet(),
          patchClassifiedKinds.map((k) => k.matrixKey).toSet(),
          seedClassifiedKinds.map((k) => k.matrixKey).toSet(),
        ].reduce((a, b) => a..addAll(b)),
        _recognizedKinds,
      );
      // The matrix has exactly one row per WireKind — 19 rows.
      expect(_matrix, hasLength(WireKind.values.length));
    });

    test('the drift gate FAILS when an emitter classification has no row', () {
      // Prove the gate is not vacuous: drop one kind from the matrix and the
      // same check the live gate uses must throw naming the missing kind.
      final missingOne = _matrix.where((r) => r.kind != 'Set<T>').toList();
      expect(
        () => _assertMatrixComplete(missingOne, _recognizedKinds),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Set<T>'),
          ),
        ),
      );
    });

    test(
      'every Enforced decode contract is recognized and claims JSON transport',
      () {
        // Encode contracts need no parallel guard here: every Enforced encode is
        // exercised at runtime by `_expectWireForm` in its path's probe (an
        // unrecognized encode throws there). The decode label is metadata the
        // probes never consult, so it gets its own EXECUTED membership check —
        // a typo'd decode string fails here instead of being inert documentation.
        for (final row in _matrix) {
          for (final entry in <(String, Cell)>[
            ('boundary', row.boundary),
            ('patch', row.patch),
            ('seed', row.seed),
          ]) {
            final (path, cell) = entry;
            if (cell is! Enforced) continue;
            expect(
              () => _checkDecodeContract(cell.decode, '$path/${row.kind}'),
              returnsNormally,
              reason: '$path/${row.kind}: unsupported decode contract',
            );
            // An Enforced cell runs the real runtime end-to-end, transport hop
            // included, so it MUST claim the JSON transport survives — a real
            // invariant, not a vacuous `isA<bool>()`.
            expect(
              cell.jsonSurvives,
              isTrue,
              reason:
                  '$path/${row.kind}: an Enforced cell must survive a '
                  'jsonEncode/jsonDecode transport hop',
            );
          }
        }
      },
    );

    test('every row names the emitter responsible', () {
      for (final row in _matrix) {
        expect(
          row.responsible.trim(),
          isNotEmpty,
          reason: '${row.kind} must name its responsible emitter',
        );
      }
    });

    test(
      'every documented omission names a reason (and an issue when one exists)',
      () {
        for (final row in _matrix) {
          for (final cell in [row.boundary, row.patch, row.seed]) {
            if (cell is Omitted) {
              expect(
                cell.reason.trim(),
                isNotEmpty,
                reason: '${row.kind} omission must say why',
              );
            }
          }
        }
        // The patch path still does not recurse into enum collection elements;
        // those omissions keep their tracking issue until that path converges.
        for (final kind in ['List<enum>', 'Map<String, enum>']) {
          final row = _matrix.firstWhere((r) => r.kind == kind);
          expect((row.patch as Omitted).issue, '#313');
        }
      },
    );
  });

  group('boundary codec honors the matrix', () {
    test(
      'every Enforced boundary kind round-trips through a real ZfaCodec',
      () {
        final covered = StringBuffer();
        void coverage(String kind) =>
            covered.writeln('COVERAGE:boundary:$kind');

        for (final row in _matrix) {
          final cell = row.boundary;
          if (cell is! Enforced) continue;
          final kind = row.kind;
          final codec = _boundaryCodec(kind);
          final sample = _boundarySample(kind);

          // encode: the exact wire form the cell prescribes.
          final wire = codec.encode(sample);
          _expectWireForm(cell, wire, 'boundary/$kind');

          // jsonSurvives: a transport hop keeps the payload decodable.
          Object? transported = wire;
          if (cell.jsonSurvives) {
            transported = jsonDecode(jsonEncode(wire));
            expect(
              transported,
              isNotNull,
              reason: 'boundary/$kind: jsonSurvives',
            );
          }

          // decode: the value resolves at the trust boundary.
          final decoded = codec.decode(transported);
          expect(
            decoded.isOk,
            isTrue,
            reason: 'boundary/$kind: decode resolved ($decoded)',
          );
          expect(
            decoded.valueOrNull,
            isNotNull,
            reason: 'boundary/$kind: value',
          );

          coverage(kind);
        }

        expect(
          _coverage(covered.toString(), 'boundary'),
          _enforcedKinds((r) => r.boundary),
          reason:
              'the boundary probe did not exercise exactly the Enforced '
              'boundary kinds in the matrix',
        );
      },
    );

    test('a corrupt boundary payload is a violation, never a throw', () {
      // The decode contract's "violation on mismatch" promise, exercised for a
      // representative scalar and a DateTime.
      final stringViolations = <FieldViolation>[];
      expect(ZorphyPatchWire.as<String>(7, '/s', stringViolations), isNull);
      expect(stringViolations.single.path, '/s');

      final dateViolations = <FieldViolation>[];
      expect(
        ZorphyPatchWire.asDateTime('not-a-date', '/t', dateViolations),
        isNull,
      );
      expect(dateViolations.single.path, '/t');
    });
  });

  group('patch envelope honors the matrix', () {
    test('every Enforced patch kind resolves/encodes per the contract', () {
      final covered = StringBuffer();
      void coverage(String kind) => covered.writeln('COVERAGE:patch:$kind');

      for (final row in _matrix) {
        final cell = row.patch;
        if (cell is! Enforced) continue;
        final kind = row.kind;
        final wire = _patchWire(kind);

        // encode: the wire value has the prescribed form.
        _expectWireForm(cell, wire, 'patch/$kind');

        // jsonSurvives: the patch wire form survives a transport hop.
        if (cell.jsonSurvives) {
          final transported = jsonDecode(jsonEncode(wire));
          expect(transported, isNotNull, reason: 'patch/$kind: jsonSurvives');
        }

        // decode: the ZorphyPatchWire reader resolves the value; a mismatch is
        // a violation, never a throw.
        final (value, violations) = _patchRead(kind, wire);
        expect(
          violations,
          isEmpty,
          reason: 'patch/$kind: well-formed wire decodes cleanly',
        );
        expect(value, isNotNull, reason: 'patch/$kind: value resolved');

        final (badValue, badViolations) = _patchRead(
          kind,
          _patchMismatch(kind),
        );
        expect(badValue, isNull, reason: 'patch/$kind: mismatch is null');
        expect(
          badViolations,
          isNotEmpty,
          reason: 'patch/$kind: mismatch is a violation, not a throw',
        );

        coverage(kind);
      }

      expect(
        _coverage(covered.toString(), 'patch'),
        _enforcedKinds((r) => r.patch),
        reason:
            'the patch probe did not execute exactly the Enforced patch '
            'kinds in the matrix',
      );
    });
  });

  group('mock seeder honors the matrix', () {
    test(
      'every Enforced seed kind has a representative non-null sample of its runtime type',
      () {
        // The seed column is a representative-sample contract (see the file
        // header): zorphy's `MockFixtureEmitter` is an unexported source
        // emitter with no runtime entry point, so this asserts the SHAPE a
        // generated fixture's seed value takes. The seeder's kind coverage is
        // pinned by the drift gate, derived from `seedClassifiedKinds`.
        final covered = StringBuffer();
        void coverage(String kind) => covered.writeln('COVERAGE:seed:$kind');

        for (final row in _matrix) {
          final cell = row.seed;
          if (cell is! Enforced) continue;
          final kind = row.kind;
          final seed = _seedSample(kind);
          _expectWireForm(cell, seed, 'seed/$kind');
          coverage(kind);
        }

        expect(
          _coverage(covered.toString(), 'seed'),
          _enforcedKinds((r) => r.seed),
          reason:
              'the seed probe did not exercise exactly the Enforced seed '
              'kinds in the matrix',
        );
      },
    );

    test(
      'every Enforced seed sample is an instance of the kind it claims to seed',
      () {
        // The seed column is a representative-sample contract (see the file
        // header): it pins the RUNTIME TYPE a generated fixture's seed value
        // takes for each kind. A non-null check alone is vacuous — a `String`
        // row seeded with `7` would pass — so this asserts the sample's type
        // against the kind, fail-closed. A wrong `_seedSample` literal (or a
        // kind whose sample drifts to another runtime type) fails here instead
        // of pinning the test's own literals.
        for (final row in _matrix) {
          final cell = row.seed;
          if (cell is! Enforced) continue;
          final kind = row.kind;
          final seed = _seedSample(kind);
          expect(
            _seedTypeMatches(kind, seed),
            isTrue,
            reason:
                'seed/$kind: sample "$seed" (${seed.runtimeType}) is not an '
                'instance of the runtime type the $kind seed contract pins',
          );
        }
      },
    );
  });
}

/// Whether a representative [seed] sample is an instance of the runtime type
/// the [kind]'s seed contract pins — the single authority for the seed
/// column's type contract (an unknown enforced kind throws, so a new row
/// cannot silently skip the check).
bool _seedTypeMatches(String kind, Object? seed) {
  switch (kind) {
    case 'String':
      return seed is String;
    case 'int':
      return seed is int;
    case 'bool':
      return seed is bool;
    case 'double':
      return seed is double;
    case 'num':
      return seed is num;
    case 'DateTime':
      return seed is DateTime;
    case 'Duration':
      return seed is Duration;
    case 'enum':
      return seed is AccountTier;
    case 'List<T>':
      return seed is List<Object?>;
    case 'Map<String, V>':
      return seed is Map<String, Object?>;
    case 'Set<T>':
      return seed is Set<Object?>;
    case 'Map<K, V> (non-String key)':
      return seed is Map<int, int>;
    default:
      throw StateError('no seed type contract for enforced kind $kind');
  }
}

/// Extracts the `COVERAGE:<path>:<kind>` set a probe emitted.
Set<String> _coverage(String trace, String path) => trace
    .split('\n')
    .where((l) => l.startsWith('COVERAGE:$path:'))
    .map((l) => l.substring(('COVERAGE:$path:').length).trim())
    .toSet();

/// The representative patch wire value per enforced patch kind.
Object? _patchWire(String kind) {
  switch (kind) {
    case 'String':
      return 'x';
    case 'int':
      return 7;
    case 'bool':
      return true;
    case 'double':
      return 1; // a JSON int is a legal double
    case 'num':
      return 9007199254740993; // an int a double cannot represent exactly
    case 'DateTime':
      return '2026-11-23T00:00:00.000Z';
    case 'enum':
      return 'pro';
    case 'List<T>':
      return <Object?>['a', 'b'];
    case 'Map<String, V>':
      return <String, Object?>{'x': 1, 'y': 2};
    default:
      throw StateError('no patch wire for enforced kind $kind');
  }
}

/// A same-typed but wrong-shaped value per enforced patch kind.
Object? _patchMismatch(String kind) {
  switch (kind) {
    case 'String':
      return 7;
    case 'int':
      return 'x';
    case 'bool':
      return 'no';
    case 'double':
      return 'free';
    case 'num':
      return 'nope';
    case 'DateTime':
      return 'not-a-date';
    case 'enum':
      return 'nope';
    case 'List<T>':
      return <Object?>[1];
    case 'Map<String, V>':
      return <String, Object?>{'x': 'y'};
    default:
      throw StateError('no patch mismatch for enforced kind $kind');
  }
}

/// Reads a patch wire [raw] through the matching `ZorphyPatchWire` helper,
/// returning the resolved value and the violations collected (never a throw).
(Object?, List<FieldViolation>) _patchRead(String kind, Object? raw) {
  final violations = <FieldViolation>[];
  Object? value;
  switch (kind) {
    case 'String':
      value = ZorphyPatchWire.as<String>(raw, '/s', violations);
    case 'int':
      value = ZorphyPatchWire.as<int>(raw, '/i', violations);
    case 'bool':
      value = ZorphyPatchWire.as<bool>(raw, '/b', violations);
    case 'double':
      value = ZorphyPatchWire.asDouble(raw, '/d', violations);
    case 'num':
      value = ZorphyPatchWire.asNum(raw, '/n', violations);
    case 'DateTime':
      value = ZorphyPatchWire.asDateTime(raw, '/t', violations);
    case 'enum':
      value = ZorphyPatchWire.enumByName(
        AccountTier.values,
        raw,
        '/tier',
        violations,
      );
    case 'List<T>':
      value = ZorphyPatchWire.listValue<String>(
        raw,
        '/tags',
        violations,
        (element, path, vs) => ZorphyPatchWire.as<String>(element, path, vs),
      );
    case 'Map<String, V>':
      value = ZorphyPatchWire.mapValue<String, int>(
        raw,
        '/scores',
        violations,
        decodeKey: ZorphyPatchWire.stringKey,
        decodeValue: (element, path, vs) =>
            ZorphyPatchWire.as<int>(element, path, vs),
      );
    default:
      throw StateError('no patch reader for enforced kind $kind');
  }
  return (value, violations);
}
