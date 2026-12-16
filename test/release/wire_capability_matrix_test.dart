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
// The cross-emitter wire-kind vocabulary is deliberately not exported from
// zorphy's barrel; this matrix is its named consumer (arrrrny/zorphy#1113).
// This path is coupled to zorphy's private source layout: re-check it whenever
// the zorphy constraint in pubspec.yaml moves.
// ignore: implementation_imports
import 'package:zorphy/src/emission/wire_kind.dart';

import '../unit/store/composite_key_fixtures.dart';
import 'fixtures/zfa_wire_patch_fixture.dart';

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

/// One cell of the KEY column: what a principal-key path must produce for a
/// field kind, or why it is not enforced yet.
sealed class KeyCell {
  const KeyCell();
}

/// A key-path behavior this file PROVES by running zuraffa_core's real
/// principal-key codec: [text] is the EXACT canonical text (or JSON) the path
/// must produce for the row's representative key, so a wrong digest fails here.
final class KeyEnforced extends KeyCell {
  /// The exact expected text — a canonical key digest, or the key wire's JSON.
  final String text;

  const KeyEnforced(this.text);
}

/// A known divergence on a key path, documented and not yet enforced.
final class KeyOmitted extends KeyCell {
  /// The tracking issue, when one exists.
  final String? issue;

  /// Why the cell is not enforced yet.
  final String reason;

  const KeyOmitted({this.issue, required this.reason});
}

/// One field kind's behavior across the four PRINCIPAL-KEY identity paths
/// (#150) — the matrix's key column.
///
/// The field-kind column above answers "how does this kind cross a wire"; this
/// column answers "how does an entity whose principal key is this kind get
/// ADDRESSED" on each path that persists or forwards identity:
///
///   * `storeBucket` — the digest `ZfaStore` buckets the row by,
///   * `outboxKeyWire` — the `entityKeyWire` a `ZfaOutboxEntry` persists,
///   * `linkFrame`   — the identity a replica recovers from the frame it
///                     receives (a JSON hop must not change it),
///   * `walTaskIdentity` — how the WAL and task seams stringify identity.
final class KeyRow {
  /// The field kind, EXACTLY a [WireRow.kind].
  final String kind;

  final KeyCell storeBucket;
  final KeyCell outboxKeyWire;
  final KeyCell linkFrame;
  final KeyCell walTaskIdentity;

  const KeyRow({
    required this.kind,
    required this.storeBucket,
    required this.outboxKeyWire,
    required this.linkFrame,
    required this.walTaskIdentity,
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
    responsible: 'ZfaCodec boundary / ZfaPatchDecoder<T> (zorphy #600)',
    // A `ZorphyPatch<T>` field is reachable only from an `@ZorphyIntent`
    // payload (an entity carries values, never a patch), and zuraffa_core
    // never inspects a patch's fields: it encodes through the patch's own
    // `toWire()` and decodes through the `ZfaPatchDecoder<T>` the app supplies
    // (`ZfaLink.send` / `Stream<ZorphyPatch<T>>`). The boundary cell therefore
    // runs the GENERATED `ZfaWireDraftPatch` from
    // `fixtures/zfa_wire_patch_fixture.dart` — a real `@ZorphyEntity` sibling
    // whose `toEnvelope()` / `fromWire()` zorphy emitted — not a hand-written
    // `implements ZorphyPatch`. The row proves the generated code satisfies the
    // boundary zuraffa_core delegates to, which is exactly what zorphy #600
    // changed.
    boundary: Enforced(
      encode: 'nested toWire()',
      jsonSurvives: true,
      decode: 'recursive fromWire (re-pathed violations)',
    ),
    patch: Omitted(
      reason: 'a patch-typed field is not a patch-envelope field kind',
    ),
    seed: Omitted(
      reason: 'MockData does not construct a patch; no seed branch',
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
/// The KEY column (#150): every field kind the field-kind matrix carries, with
/// its contract on each of the four principal-key identity paths.
///
/// A kind is `KeyEnforced` only when a representative key of that kind runs
/// through the real kernel codec in [_keyColumnTests] and produces the EXACT
/// text recorded here — so a digest that stops being canonical, or a wire that
/// stops being JSON-safe, fails this table instead of rotting as documentation.
/// Where the kernel has no contract yet the cells are `KeyOmitted` with the
/// reason and the tracking issue: an omission can never be silent.
///
/// The representative keys are the field-kind column's own: a `String`, `num`,
/// `bool`, `DateTime`, enum and `List` key go through a scalar-keyed entity, and
/// a `Map` key through a COMPOSITE-keyed one (a `Map` key value IS the composite
/// form, so it is inlined rather than wrapped under a field name).
const _keyMatrix = <KeyRow>[
  KeyRow(
    kind: 'String',
    storeBucket: KeyEnforced('m{"key":s"x"}'),
    outboxKeyWire: KeyEnforced('{"key":"x"}'),
    linkFrame: KeyEnforced('m{"key":s"x"}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'int',
    storeBucket: KeyEnforced('m{"key":i7}'),
    outboxKeyWire: KeyEnforced('{"key":7}'),
    linkFrame: KeyEnforced('m{"key":i7}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'bool',
    storeBucket: KeyEnforced('m{"key":btrue}'),
    outboxKeyWire: KeyEnforced('{"key":true}'),
    linkFrame: KeyEnforced('m{"key":btrue}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'double',
    storeBucket: KeyEnforced('m{"key":d1.5}'),
    outboxKeyWire: KeyEnforced('{"key":1.5}'),
    linkFrame: KeyEnforced('m{"key":d1.5}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'num',
    storeBucket: KeyEnforced('m{"key":i7}'),
    outboxKeyWire: KeyEnforced('{"key":7}'),
    linkFrame: KeyEnforced('m{"key":i7}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'DateTime',
    storeBucket: KeyEnforced('m{"key":s"2026-11-23T00:00:00.000Z"}'),
    outboxKeyWire: KeyEnforced('{"key":"2026-11-23T00:00:00.000Z"}'),
    linkFrame: KeyEnforced('m{"key":s"2026-11-23T00:00:00.000Z"}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Duration',
    storeBucket: KeyOmitted(
      reason: 'a Duration is sealed out of the canonical key by construction: it has no stable wire form (the field-kind column omits it for the same reason), so a Duration-keyed entity cannot be addressed across a persistence boundary at all',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'a Duration is sealed out of the canonical key by construction: it has no stable wire form (the field-kind column omits it for the same reason), so a Duration-keyed entity cannot be addressed across a persistence boundary at all',
    ),
    linkFrame: KeyOmitted(
      reason: 'a Duration is sealed out of the canonical key by construction: it has no stable wire form (the field-kind column omits it for the same reason), so a Duration-keyed entity cannot be addressed across a persistence boundary at all',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'enum',
    storeBucket: KeyEnforced('m{"key":s"pro"}'),
    outboxKeyWire: KeyEnforced('{"key":"pro"}'),
    linkFrame: KeyEnforced('m{"key":s"pro"}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Uint8List',
    storeBucket: KeyOmitted(
      reason: 'bytes are not a JSON value and have no canonical text; a binary key would need a base64 wire form this kernel does not define',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'bytes are not a JSON value and have no canonical text; a binary key would need a base64 wire form this kernel does not define',
    ),
    linkFrame: KeyOmitted(
      reason: 'bytes are not a JSON value and have no canonical text; a binary key would need a base64 wire form this kernel does not define',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Uri',
    storeBucket: KeyOmitted(
      reason: 'a Uri has no canonical wire form here (its `toString()` is a stable text but nothing declares it the key form), so it is refused rather than silently keyed by a printed string',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'a Uri has no canonical wire form here (its `toString()` is a stable text but nothing declares it the key form), so it is refused rather than silently keyed by a printed string',
    ),
    linkFrame: KeyOmitted(
      reason: 'a Uri has no canonical wire form here (its `toString()` is a stable text but nothing declares it the key form), so it is refused rather than silently keyed by a printed string',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'nested entity',
    storeBucket: KeyOmitted(
      reason: 'a nested entity is not a key VALUE kind: identity is a scalar or a composite map, and a nested entity key would have to be flattened by the generated `encodeKey` (zorphy#843) first',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'a nested entity is not a key VALUE kind: identity is a scalar or a composite map, and a nested entity key would have to be flattened by the generated `encodeKey` (zorphy#843) first',
    ),
    linkFrame: KeyOmitted(
      reason: 'a nested entity is not a key VALUE kind: identity is a scalar or a composite map, and a nested entity key would have to be flattened by the generated `encodeKey` (zorphy#843) first',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'ZorphyPatch<T>',
    storeBucket: KeyOmitted(
      reason: 'a patch is a delta, not an identity: it CARRIES a principal key but is never one',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'a patch is a delta, not an identity: it CARRIES a principal key but is never one',
    ),
    linkFrame: KeyOmitted(
      reason: 'a patch is a delta, not an identity: it CARRIES a principal key but is never one',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'generic type param (T)',
    storeBucket: KeyOmitted(
      reason: 'an unbound type parameter has no runtime kind, so the kernel cannot canonicalize it; the caller supplies a concrete K',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'an unbound type parameter has no runtime kind, so the kernel cannot canonicalize it; the caller supplies a concrete K',
    ),
    linkFrame: KeyOmitted(
      reason: 'an unbound type parameter has no runtime kind, so the kernel cannot canonicalize it; the caller supplies a concrete K',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'List<T>',
    storeBucket: KeyEnforced('m{"key":l[s"a",s"b"]}'),
    outboxKeyWire: KeyEnforced('{"key":["a","b"]}'),
    linkFrame: KeyEnforced('m{"key":l[s"a",s"b"]}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Map<String, V>',
    // The WIRE is arity-shaped now, but the identity keeps its pre-arity text:
    // zfaPrincipalKeyWireDigest normalizes the legacy envelope onto it, so an
    // index row persisted before the shaping stays addressable (#244).
    storeBucket: KeyEnforced('m{"@key":m{"x":i1}}'),
    outboxKeyWire: KeyEnforced('{"key":{"x":1}}'),
    linkFrame: KeyEnforced('m{"@key":m{"x":i1}}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Set<T>',
    storeBucket: KeyOmitted(
      reason: 'a Set is unordered, so a canonical text would have to sort it — an identity the kernel does not define; a key must be a List (ordered) or a Map (sorted by key)',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'a Set is unordered, so a canonical text would have to sort it — an identity the kernel does not define; a key must be a List (ordered) or a Map (sorted by key)',
    ),
    linkFrame: KeyOmitted(
      reason: 'a Set is unordered, so a canonical text would have to sort it — an identity the kernel does not define; a key must be a List (ordered) or a Map (sorted by key)',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Map<K, V> (non-String key)',
    storeBucket: KeyOmitted(
      reason:
          'a non-String map key has no JSON form, so it cannot be a key wire',
    ),
    outboxKeyWire: KeyOmitted(
      reason:
          'a non-String map key has no JSON form, so it cannot be a key wire',
    ),
    linkFrame: KeyOmitted(
      reason:
          'a non-String map key has no JSON form, so it cannot be a key wire',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'scalar catch-all',
    storeBucket: KeyOmitted(
      reason: 'the catch-all is BY DESIGN refused: an opaque object prints by address, so accepting it would key a row by something that changes between runs',
    ),
    outboxKeyWire: KeyOmitted(
      reason: 'the catch-all is BY DESIGN refused: an opaque object prints by address, so accepting it would key a row by something that changes between runs',
    ),
    linkFrame: KeyOmitted(
      reason: 'the catch-all is BY DESIGN refused: an opaque object prints by address, so accepting it would key a row by something that changes between runs',
    ),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'List<enum>',
    storeBucket: KeyEnforced('m{"key":l[s"pro"]}'),
    outboxKeyWire: KeyEnforced('{"key":["pro"]}'),
    linkFrame: KeyEnforced('m{"key":l[s"pro"]}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
  KeyRow(
    kind: 'Map<String, enum>',
    // Same dual-read as the Map<String, V> row: the persisted wire is shaped
    // by arity, the identity text is the pre-arity one (#244).
    storeBucket: KeyEnforced('m{"@key":m{"tier":s"pro"}}'),
    outboxKeyWire: KeyEnforced('{"key":{"tier":"pro"}}'),
    linkFrame: KeyEnforced('m{"@key":m{"tier":s"pro"}}'),
    walTaskIdentity: KeyOmitted(
      reason:
          'a WAL `recordId` is `wal-<sequence>-<intentDigest>` — a corruption '
          'check over the payload, never a principal key — and a `taskId` is '
          'caller-supplied; neither seam addresses an entity by its key, so '
          'there is no key identity to enforce on this path',
    ),
  ),
];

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

/// The representative descriptor + key a key-column row is proved with.
///
/// `null` means the kind cannot be a principal key, and every cell of its row
/// must then be [KeyOmitted] — a row may never claim an enforcement the tests
/// do not actually run.
(ZorphyEntityDescriptor<ZorphyEntityBase<Object>>, Object)? _keyProbe(
  String kind,
) {
  switch (kind) {
    case 'String':
      return (KeyedDescriptor.instance, 'x');
    case 'int':
      return (KeyedDescriptor.instance, 7);
    case 'bool':
      return (KeyedDescriptor.instance, true);
    case 'double':
      return (KeyedDescriptor.instance, 1.5);
    case 'num':
      // A `num` that is an int keeps its int tag: the wire carries the value's
      // own kind, not the declared one.
      return (KeyedDescriptor.instance, 7);
    case 'DateTime':
      return (
        KeyedDescriptor.instance,
        DateTime.parse('2026-11-23T00:00:00.000Z'),
      );
    case 'enum':
      return (KeyedDescriptor.instance, AccountTier.pro);
    case 'List<T>':
      return (KeyedDescriptor.instance, <String>['a', 'b']);
    case 'List<enum>':
      return (KeyedDescriptor.instance, <AccountTier>[AccountTier.pro]);
    case 'Map<String, V>':
      return (KeyedDescriptor.instance, <String, Object?>{'x': 1});
    case 'Map<String, enum>':
      return (
        KeyedDescriptor.instance,
        <String, Object?>{'tier': AccountTier.pro},
      );
    default:
      return null;
  }
}

/// The completeness check for the key column, factored out so a test can prove
/// it fails when a field kind has no key row.
void _assertKeyMatrixComplete(List<KeyRow> rows, Set<String> fieldKinds) {
  final covered = rows.map((r) => r.kind).toSet();
  if (covered.length != rows.length) {
    throw StateError('duplicate key-matrix rows: $covered');
  }
  final missing = fieldKinds.difference(covered);
  final orphaned = covered.difference(fieldKinds);
  if (missing.isNotEmpty || orphaned.isNotEmpty) {
    throw StateError(
      'key-column drift: field kinds without a key row=$missing, '
      'key rows for no field kind=$orphaned',
    );
  }
}

/// Runs one key-column row through zuraffa_core's real principal-key codec and
/// asserts every enforced cell EXACTLY — the store digest, the persisted key
/// wire, and the identity a replica recovers after a JSON hop.
void _probeKeyRow(KeyRow row) {
  final probe = _keyProbe(row.kind);
  if (probe == null) {
    for (final entry in <(String, KeyCell)>[
      ('storeBucket', row.storeBucket),
      ('outboxKeyWire', row.outboxKeyWire),
      ('linkFrame', row.linkFrame),
    ]) {
      expect(
        entry.$2,
        isA<KeyOmitted>(),
        reason:
            '${row.kind}/${entry.$1}: a kind with no representative key cannot '
            'claim an enforced key contract',
      );
    }
    return;
  }
  final (descriptor, key) = probe;
  final digest = zfaPrincipalKeyDigest(descriptor, key);
  final wire = zfaEncodePrincipalKey(descriptor, key);

  expect(
    row.storeBucket,
    isA<KeyEnforced>(),
    reason: '${row.kind}/storeBucket: a key of this kind IS addressable',
  );
  expect(
    digest,
    (row.storeBucket as KeyEnforced).text,
    reason: '${row.kind}: the store buckets the row by this digest',
  );

  expect(
    row.outboxKeyWire,
    isA<KeyEnforced>(),
    reason: '${row.kind}/outboxKeyWire: a key of this kind IS persistable',
  );
  expect(
    jsonEncode(wire),
    (row.outboxKeyWire as KeyEnforced).text,
    reason: '${row.kind}: the outbox persists this exact key wire',
  );

  expect(
    row.linkFrame,
    isA<KeyEnforced>(),
    reason: '${row.kind}/linkFrame: a key of this kind IS forwardable',
  );
  // The frame a replica receives has been through the transport, so the key
  // arrives as decoded JSON — and must still digest to the SAME identity.
  final persisted = (jsonDecode(jsonEncode(wire)) as Map)
      .cast<String, Object?>();
  expect(
    zfaPrincipalKeyWireDigest(persisted),
    digest,
    reason: '${row.kind}: a JSON hop must not change the identity',
  );
  final decoded = zfaDecodePrincipalKey(descriptor, persisted);
  expect(
    decoded,
    isA<BoundaryOk<Object>>(),
    reason: '${row.kind}: the persisted key wire must decode',
  );
  expect(
    (row.linkFrame as KeyEnforced).text,
    digest,
    reason: '${row.kind}: a replica addresses the row by the same digest',
  );
}

/// The key column's own contract tests. Called from [main] so the field-kind
/// group above stays the matrix's first half.
void _keyColumnTests() {
  group('the key column — principal-key identity (#150)', () {
    test(
      'covers every field kind the field-kind matrix carries (drift gate)',
      () {
        expect(
          () => _assertKeyMatrixComplete(
            _keyMatrix,
            _matrix.map((r) => r.kind).toSet(),
          ),
          returnsNormally,
          reason: 'the live key column must be complete',
        );
        expect(
          _keyMatrix,
          hasLength(_matrix.length),
          reason: 'one key row per field kind, no more',
        );
      },
    );

    test('the key drift gate FAILS when a field kind has no key row', () {
      // Prove the gate is not vacuous: drop a kind and the same check the live
      // gate uses must throw naming the missing kind.
      final missingOne = _keyMatrix.where((r) => r.kind != 'Set<T>').toList();
      expect(
        () => _assertKeyMatrixComplete(
          missingOne,
          _matrix.map((r) => r.kind).toSet(),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Set<T>'),
          ),
        ),
      );
    });

    test('every Enforced key cell is executed and exact', () {
      for (final row in _keyMatrix) {
        _probeKeyRow(row);
      }
    });

    test('no key path claims a WAL/task identity it does not have', () {
      for (final row in _keyMatrix) {
        expect(
          row.walTaskIdentity,
          isA<KeyOmitted>(),
          reason:
              '${row.kind}: the WAL record id and the task id are not '
              'principal-key paths',
        );
        expect(
          (row.walTaskIdentity as KeyOmitted).reason.trim(),
          isNotEmpty,
          reason: '${row.kind}: an omitted key cell must say why',
        );
      }
    });

    test('two keys that print alike never share a digest', () {
      // The criterion this column exists to pin: `1` and `'1'`, `true` and
      // `'true'`, and a list from two different instances.
      final descriptor = KeyedDescriptor.instance;
      expect(
        zfaPrincipalKeyDigest(descriptor, 1),
        isNot(zfaPrincipalKeyDigest(descriptor, '1')),
      );
      expect(
        zfaPrincipalKeyDigest(descriptor, true),
        isNot(zfaPrincipalKeyDigest(descriptor, 'true')),
      );
      expect(
        zfaPrincipalKeyDigest(descriptor, <int>[1, 2]),
        zfaPrincipalKeyDigest(descriptor, <int>[1, 2]),
      );
    });
  });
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
    case 'ZorphyPatch<T>':
      // The GENERATED patch (zorphy emits `ZfaWireDraftPatch` beside the
      // `$ZfaWireDraft` spec): encode through its own `toEnvelope()`, decode
      // through its own `fromWire()`, and carry ITS violations out — including
      // the re-pathed pointers it derives from the ops envelope.
      return ZfaCodec<Object?>(
        encode: (value) => (value as ZfaWireDraftPatch).toEnvelope(),
        decode: (raw) => switch (ZfaWireDraftPatch.fromWire(
          (raw as Map<Object?, Object?>).cast<String, Object?>(),
        )) {
          final BoundaryOk<ZfaWireDraftPatch> ok => BoundaryOk<Object?>(
            ok.value,
          ),
          final BoundaryErr<ZfaWireDraftPatch> err => BoundaryErr<Object?>(
            targetType: err.targetType,
            violations: err.violations,
          ),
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
      return ZfaWireDraftPatch(
        id: const PatchValue<String>.set('draft-1'),
        name: const PatchValue<String>.set('drafted'),
        revision: const PatchValue<int>.set(2),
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
  _keyColumnTests();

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

    test('every Enforced decode contract is recognized and claims JSON transport', () {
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
    });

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
    test('every Enforced seed kind has a representative non-null sample of its runtime type', () {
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
    });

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
