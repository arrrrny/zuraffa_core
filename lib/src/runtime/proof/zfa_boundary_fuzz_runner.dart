import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_boundary_fuzz_runner.zorphy.dart';

/// One malformed-input probe against an entity's wire boundary (ZFC-016).
///
/// A Zorphy value archetype: it is fields only, so the generator owns equality,
/// `hashCode`, `toString`, `copyWith`, the lenses and the wire codec instead of
/// this library writing them by hand.
@ZorphyValue()
@immutable
class $ZfaFuzzCase {
  /// Creates a fuzz case identified by [id] that feeds [wire] at [pointer].
  const $ZfaFuzzCase({
    required this.id,
    required this.pointer,
    required this.category,
    required this.wire,
    required this.corpusIndex,
  });

  /// The stable, document-order case id (`BF-###`).
  final String id;

  /// The JSON pointer the case attacks (`/` for the whole document).
  final String pointer;

  /// The malformed-input category (`empty-document`, `missing`, `null`,
  /// `wrong-type`).
  final String category;

  /// The wire document this case feeds the boundary decoder.
  final Map<String, Object?> wire;

  /// The corpus entry this case was derived from.
  final int corpusIndex;
}

/// One fuzz case's result (ZFC-016).
///
/// A Zorphy value archetype — two fields and nothing else, so equality and the
/// wire codec are generated.
@ZorphyValue()
@immutable
class $ZfaFuzzOutcome {
  /// Creates an outcome for [probe].
  const $ZfaFuzzOutcome({required this.probe, required this.refused});

  /// The case this outcome belongs to.
  final ZfaFuzzCase probe;

  /// Whether the boundary decoder refused the malformed wire with a typed
  /// [ZorphyBoundaryResult] error rather than accepting it.
  final bool refused;
}

/// A corpus entry the runner could not seed cases from (ZFC-016).
///
/// A Zorphy value archetype — two fields and nothing else, so equality and the
/// wire codec are generated.
@ZorphyValue()
@immutable
class $ZfaFuzzRejection {
  /// Creates a rejection for the corpus [index] with [reason].
  const $ZfaFuzzRejection({required this.index, required this.reason});

  /// The corpus entry's index.
  final int index;

  /// Why the entry was unusable as a fuzz seed.
  final String reason;
}

/// The boundary fuzz run's result (ZFC-016).
///
/// A Zorphy value archetype: the two row lists and the corpus size are the whole
/// state, so equality, `hashCode` and the wire codec are generated. The derived
/// getters are behavior, not state, so they live in [ZfaFuzzReportDerived]
/// beside the archetype rather than in its declaration.
@ZorphyValue()
@immutable
class $ZfaFuzzReport {
  /// Creates a fuzz report.
  const $ZfaFuzzReport({
    required this.rows,
    required this.rejected,
    required this.corpusSize,
  });

  /// Every fuzz case's outcome, in stable order.
  final List<ZfaFuzzOutcome> rows;

  /// Corpus entries that could not seed cases.
  final List<ZfaFuzzRejection> rejected;

  /// How many corpus entries the runner was given.
  final int corpusSize;
}

/// The verdict arithmetic over a [ZfaFuzzReport]'s captured rows.
///
/// Behavior, not state: the generator emits exactly the fields an archetype
/// declares, so a derived getter declared inside the archetype would become a
/// constructor argument and an equality member. It is an extension here so the
/// call site stays `report.cleanCases`.
extension ZfaFuzzReportDerived on ZfaFuzzReport {
  /// The number of cases the boundary refused with a typed error.
  int get cleanCases => rows.where((row) => row.refused).length;

  /// The number of cases the boundary wrongly accepted.
  int get leakedCases => rows.where((row) => !row.refused).length;

  /// Whether the run covered every boundary and refused every malformed value.
  ///
  /// A run that produced no cases proves nothing, so it is never [passed]; an
  /// unusable corpus entry is a failed seed, not a silent skip.
  bool get passed => rows.isNotEmpty && leakedCases == 0 && rejected.isEmpty;
}

/// A boundary fuzz runner over one entity type's generated wire boundary
/// (ZFC-016).
///
/// Trust boundaries are where a malformed payload must never become a raw
/// `TypeError` or, worse, an accepted entity: the run crosses every generated
/// field ([ZorphyEntityDescriptor.fields]) with every malformed kind (absent,
/// `null`, wrong type) and adds one whole-document case per corpus entry. The
/// cases are derived mechanically — never from a hand-written list — so a new
/// field cannot ship without its boundary cases.
///
/// A [ZorphyEntityDescriptor.fields] entry carries no nullability, so a field
/// whose absent/`null` wire is VALID is declared through [nullableFields]: it
/// is still probed for a wrong type, but an absent or `null` value is not a
/// malformed case (issue #372).
///
/// The run is deterministic: the same descriptor and corpus produce the same
/// case ids in the same order, and repeated [run] calls are identical.
///
/// A corpus entry the decoder cannot round-trip is reported as a
/// [ZfaFuzzRejection] and contributes no cases: a malformed seed cannot prove
/// a boundary.
final class ZfaBoundaryFuzzRunner<T extends ZorphyEntityBase<Object?>> {
  /// Creates a fuzz runner over [_descriptor]'s boundary, seeding from [corpus].
  ///
  /// The corpus must not be empty: a fuzz run with nothing to seed from would
  /// be a vacuous green, so it is refused here rather than reported as a pass.
  ///
  /// [nullableFields] names the fields whose absent/`null` wire is valid: no
  /// `missing` or `null` case is derived for them, while the wrong-type case
  /// is kept. The descriptor cannot answer nullability, so the caller declares
  /// it (issue #372). A name that is not a field of the descriptor is refused
  /// with an [ArgumentError]: a typo would otherwise silently weaken the proof.
  ///
  /// [wireNames] optionally remaps a field name to the wire key it is stored
  /// under, so the derived probes mutate the actual wire key instead of
  /// assuming `field.name` (issue #669). A `null` (the default) means the wire
  /// key equals the field name.
  ZfaBoundaryFuzzRunner({
    required this._descriptor,
    required List<Map<String, Object?>> corpus,
    Set<String> nullableFields = const <String>{},
    this.wireNames,
  }) : _corpus = List<Map<String, Object?>>.of(corpus),
       _nullableFields = <String>{...nullableFields} {
    if (_corpus.isEmpty) {
      throw ArgumentError.value(corpus, 'corpus', 'must not be empty');
    }
    final fieldNames = <String>{
      for (final field in _descriptor.fields) field.name,
    };
    for (final name in _nullableFields) {
      if (!fieldNames.contains(name)) {
        throw ArgumentError.value(
          name,
          'nullableFields',
          'is not a field of ${_descriptor.typeName}',
        );
      }
    }
  }

  final ZorphyEntityDescriptor<T> _descriptor;
  final List<Map<String, Object?>> _corpus;
  final Set<String> _nullableFields;

  /// Field name → wire key remap (issue #669); `null` when unset.
  final Map<String, String>? wireNames;

  /// Runs every derived case over every usable corpus entry.
  ZfaFuzzReport run() {
    final rows = <ZfaFuzzOutcome>[];
    final rejected = <ZfaFuzzRejection>[];
    for (var index = 0; index < _corpus.length; index++) {
      final seed = _corpus[index];
      bool seedOk;
      try {
        seedOk = _descriptor.fromWire(seed).isOk;
      } on Object {
        // A boundary that throws on a seed did not accept it: reject the seed
        // rather than crash the run (issue #669).
        seedOk = false;
      }
      if (!seedOk) {
        rejected.add(
          ZfaFuzzRejection.fromTrusted(
            index: index,
            reason: 'corpus entry $index is not a valid wire document',
          ),
        );
        continue;
      }
      for (final probe in _casesFor(seed, index)) {
        bool refused;
        try {
          refused = !_descriptor.fromWire(probe.wire).isOk;
        } on Object {
          // A boundary that throws instead of returning BoundaryErr on a
          // malformed value did not accept it: refuse the probe, do not crash.
          refused = true;
        }
        rows.add(ZfaFuzzOutcome.fromTrusted(probe: probe, refused: refused));
      }
    }
    return ZfaFuzzReport.fromTrusted(
      rows: List<ZfaFuzzOutcome>.unmodifiable(rows),
      rejected: List<ZfaFuzzRejection>.unmodifiable(rejected),
      corpusSize: _corpus.length,
    );
  }

  /// The cases for one corpus entry, ids keyed by (entry, pointer, category).
  List<ZfaFuzzCase> _casesFor(Map<String, Object?> seed, int corpusIndex) {
    // When every field is nullable the empty document is VALID wire, so the
    // document-level probe would be a false leak; skip it (issue #669).
    final allFieldsNullable = _descriptor.fields.every(
      (f) => _nullableFields.contains(f.name),
    );
    final cases = <ZfaFuzzCase>[
      if (!allFieldsNullable)
        ZfaFuzzCase.fromTrusted(
          id: _id(corpusIndex, '/'),
          pointer: '/',
          category: 'empty-document',
          wire: const <String, Object?>{},
          corpusIndex: corpusIndex,
        ),
    ];
    final malformed = <String, Map<String, Object?>>{};
    for (final field in _descriptor.fields) {
      final fieldName = field.name;
      // Probe the actual wire key (field name → wire name), not field.name
      // (issue #669); a null remap means the wire key equals the field name.
      final wireKey = wireNames?[fieldName] ?? fieldName;
      if (!_nullableFields.contains(fieldName)) {
        malformed['$wireKey/missing'] = Map<String, Object?>.of(seed)
          ..remove(wireKey);
        malformed['$wireKey/null'] = <String, Object?>{...seed, wireKey: null};
      }
      malformed['$wireKey/wrong-type'] = <String, Object?>{
        ...seed,
        wireKey: _wrongTypeFor(seed[wireKey]),
      };
    }
    malformed.forEach((route, wire) {
      final parts = route.split('/');
      cases.add(
        ZfaFuzzCase.fromTrusted(
          id: _id(corpusIndex, route),
          pointer: '/${parts.first}',
          category: parts.last,
          wire: wire,
          corpusIndex: corpusIndex,
        ),
      );
    });
    return cases;
  }

  /// The stable id over (corpus entry, pointer, category).
  static String _id(int corpusIndex, String route) =>
      'BF-$corpusIndex-${route.replaceAll('/', ':')}';

  /// A value guaranteed to be the wrong type for the field currently holding
  /// [value].
  ///
  /// A fixed sentinel cannot serve every field: `{}` is a *valid* wire value
  /// for an object- or map-typed field, so a boundary that correctly accepts
  /// it would be reported as a spurious leak. The sentinel is therefore
  /// derived from the seed value's own runtime type — a value of a kind the
  /// field is not holding — so the probe is malformed for that field no matter
  /// which kind it is.
  static Object? _wrongTypeFor(Object? value) {
    // A null seed has no runtime type to derive from; probe a value that is
    // not JSON at all (not a map, so it cannot be a valid map) — issue #669.
    if (value == null) return const _NonJsonSentinel();
    if (value is String) return 0;
    if (value is num) return 'not-a-number';
    if (value is bool) return 'not-a-boolean';
    if (value is List) return <String, Object?>{};
    if (value is Map) return <Object?>[];
    // Unmatched runtime type: a non-map non-JSON sentinel, malformed for every
    // JSON field type (issue #669).
    return const _NonJsonSentinel();
  }
}

/// A wire value that is not a JSON value at all — not a bool, num, String,
/// List, or Map — so it is malformed for every JSON field type. Used as the
/// wrong-type probe for a `null` (or unmatched) seed, where a runtime type
/// cannot be derived; a map would be valid for a map-typed field (issue #669).
final class _NonJsonSentinel {
  const _NonJsonSentinel();

  @override
  String toString() => '<non-json>';
}
