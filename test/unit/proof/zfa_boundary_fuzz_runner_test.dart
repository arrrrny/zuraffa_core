import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../store/fixtures.dart';
import '../../support/single_key_descriptor_doubles.dart';
import '../../support/zorphy_polymorphic_doubles.dart';

void main() {
  group('ZfaBoundaryFuzzRunner', () {
    ZfaBoundaryFuzzRunner<Product> runner({
      List<Map<String, Object?>>? corpus,
    }) => ZfaBoundaryFuzzRunner<Product>(
      descriptor: ProductDescriptor.instance,
      corpus:
          corpus ??
          <Map<String, Object?>>[
            <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.5},
          ],
    );

    test('every derived boundary case is refused with a typed error', () {
      final report = runner().run();
      expect(report.corpusSize, 1);
      expect(report.rejected, isEmpty);
      expect(report.rows, isNotEmpty);
      expect(report.rows.length, greaterThan(3));
      expect(report.cleanCases, report.rows.length);
      expect(report.leakedCases, 0);
      expect(report.passed, isTrue);
    });

    test('the document-level case is an empty-document probe', () {
      final document = runner().run().rows.first.probe;
      expect(document.pointer, '/');
      expect(document.category, 'empty-document');
      expect(document.wire, isEmpty);
      expect(document.corpusIndex, 0);
    });

    test('the cases cover every generated field plus the document', () {
      final report = runner().run();
      final pointers = <String>{
        for (final row in report.rows) row.probe.pointer,
      };
      expect(pointers, containsAll(<String>['/', '/id', '/name', '/price']));
      expect(pointers, hasLength(4));
    });

    test('each field gets missing, null and wrong-type categories', () {
      final report = runner().run();
      final categories = <String>{
        for (final row in report.rows)
          if (row.probe.pointer == '/name') row.probe.category,
      };
      expect(
        categories,
        containsAll(<String>['missing', 'null', 'wrong-type']),
      );
    });

    test('case ids are stable, unique and keyed by entry', () {
      final first = runner().run();
      final second = runner().run();
      final ids = first.rows.map((row) => row.probe.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.first, 'BF-0-:');
      expect(ids, contains('BF-0-name:missing'));
      expect(second.rows.map((row) => row.probe.id), ids);
    });

    test('a null seed probes with a non-JSON sentinel that stringifies as <non-json>', () {
      // A field whose valid wire value is null has no runtime type to derive a
      // wrong-type probe from, so the fuzzer probes the non-JSON sentinel
      // (issue #669); stringifying it exercises the sentinel's toString.
      final report = ZfaBoundaryFuzzRunner<Note>(
        descriptor: NoteDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'n1', 'body': null},
        ],
      ).run();
      final wrongType = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/body' && row.probe.category == 'wrong-type',
      );
      expect(wrongType.probe.wire.toString(), contains('<non-json>'));
    });

    test('the same field/category route in two entries cannot collide', () {
      final report = runner(
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'p1', 'name': 'A', 'price': 1.0},
          <String, Object?>{'id': 'p2', 'name': 'B', 'price': 2.0},
        ],
      ).run();
      final ids = report.rows.map((row) => row.probe.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, contains('BF-1-name:null'));
      expect(report.rows.map((r) => r.probe.corpusIndex).toSet(), <int>{0, 1});
    });

    test('a malformed corpus seed is rejected and fails the run', () {
      final report = runner(
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 7, 'name': 'Widget', 'price': 1.5},
        ],
      ).run();
      expect(report.rejected, hasLength(1));
      expect(report.rejected.single.index, 0);
      expect(report.rejected.single.reason, contains('corpus entry 0'));
      expect(report.rows, isEmpty);
      expect(report.cleanCases, 0);
      expect(report.leakedCases, 0);
      expect(report.passed, isFalse);
    });

    test('a corpus seed whose boundary throws is rejected, not fatal', () {
      // The boundary throws instead of answering a typed rejection; the runner
      // must reject the seed and keep going without crashing (review finding 3,
      // zfa_boundary_fuzz_runner.dart:194-201).
      final report = ZfaBoundaryFuzzRunner<Product>(
        descriptor: const ThrowingDescriptor<Product>(
          ProductDescriptor.instance,
        ),
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.5},
        ],
      ).run();
      expect(report.rejected, hasLength(1));
      expect(report.rejected.single.index, 0);
      expect(report.rejected.single.reason, contains('corpus entry 0'));
      expect(report.rows, isEmpty);
      expect(report.cleanCases, 0);
      expect(report.leakedCases, 0);
      expect(report.passed, isFalse);
    });

    test('a mixed corpus keeps the good seeds and flags the bad one', () {
      final report = runner(
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'p1', 'name': 'A', 'price': 1.0},
          <String, Object?>{'id': null, 'name': 'B', 'price': 2.0},
        ],
      ).run();
      expect(report.corpusSize, 2);
      expect(report.rejected.single.index, 1);
      expect(report.rows, isNotEmpty);
      expect(report.passed, isFalse);
    });

    test('an empty corpus is refused with a diagnosable error', () {
      expect(
        () => ZfaBoundaryFuzzRunner<Product>(
          descriptor: ProductDescriptor.instance,
          corpus: const <Map<String, Object?>>[],
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'corpus')
              .having((e) => e.message, 'message', 'must not be empty'),
        ),
      );
    });

    test('the wrong-type sentinel is malformed for an object-typed field', () {
      // A field whose valid wire value is a map: `{}` would be *accepted*, so
      // the derived wrong-type probe must be a non-map to stay malformed.
      final report = ZfaBoundaryFuzzRunner<Bundle>(
        descriptor: BundleDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{
            'id': 'b1',
            'meta': <String, Object?>{'k': 'v'},
          },
        ],
      ).run();
      expect(report.rejected, isEmpty);
      expect(report.leakedCases, 0);
      expect(report.passed, isTrue);
      final wrongType = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/meta' && row.probe.category == 'wrong-type',
      );
      expect(wrongType.refused, isTrue);
      expect(wrongType.probe.wire['meta'], isNot(isA<Map<Object?, Object?>>()));
    });

    test('the wrong-type sentinel is the exact derived string per kind', () {
      // The num/bool sentinels are derived strings; a `-`→`+` mutant of either
      // is still a non-number/non-boolean and would be refused all the same, so
      // only an exact-value assertion kills it. Pin both literal sentinels.
      final report = ZfaBoundaryFuzzRunner<Reading>(
        descriptor: ReadingDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'r1', 'count': 5, 'flag': true},
        ],
      ).run();
      expect(report.rejected, isEmpty);
      final count = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/count' && row.probe.category == 'wrong-type',
      );
      expect(count.probe.wire['count'], 'not-a-number');
      final flag = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/flag' && row.probe.category == 'wrong-type',
      );
      expect(flag.probe.wire['flag'], 'not-a-boolean');
    });

    test('a null seed value derives a non-JSON wrong-type sentinel (not a map)', () {
      // A field whose valid wire value is null: `_wrongTypeFor` has no runtime
      // type to derive from, so it must probe a non-map non-JSON sentinel — a
      // map would be VALID for a nullable Map field and leak (issue #669).
      final report = ZfaBoundaryFuzzRunner<Note>(
        descriptor: NoteDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'n1', 'body': null},
        ],
      ).run();
      expect(report.rejected, isEmpty);
      final wrongType = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/body' && row.probe.category == 'wrong-type',
      );
      expect(wrongType.refused, isTrue);
      expect(wrongType.probe.wire['body'], isNot(isA<Map<Object?, Object?>>()));
      expect(wrongType.probe.toString(), contains('<non-json>'));
    });

    test('a declared nullable field is not probed as missing or null', () {
      // `body` is `String?` and NoteDescriptor accepts it absent/null, so
      // those two probes are valid wire, not malformed ones (issue #372).
      final corpus = <Map<String, Object?>>[
        <String, Object?>{'id': 'n1', 'body': 'text'},
      ];
      final undeclared = ZfaBoundaryFuzzRunner<Note>(
        descriptor: NoteDescriptor.instance,
        corpus: corpus,
      ).run();
      expect(undeclared.leakedCases, 2);

      final declared = ZfaBoundaryFuzzRunner<Note>(
        descriptor: NoteDescriptor.instance,
        corpus: corpus,
        nullableFields: const <String>{'body'},
      ).run();
      final bodyCategories = <String>{
        for (final row in declared.rows)
          if (row.probe.pointer == '/body') row.probe.category,
      };
      expect(bodyCategories, <String>{'wrong-type'});
      final idCategories = <String>{
        for (final row in declared.rows)
          if (row.probe.pointer == '/id') row.probe.category,
      };
      expect(idCategories, <String>{'missing', 'null', 'wrong-type'});
      expect(declared.leakedCases, 0);
      expect(declared.passed, isTrue);
    });

    test('a nullable field name the descriptor does not have is refused', () {
      expect(
        () => ZfaBoundaryFuzzRunner<Product>(
          descriptor: ProductDescriptor.instance,
          corpus: <Map<String, Object?>>[
            <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.5},
          ],
          nullableFields: const <String>{'boddy'},
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'nullableFields')
              .having((e) => e.message, 'message', 'is not a field of Product'),
        ),
      );
    });

    test('a boundary that leaks a malformed value is a failed case', () {
      // A deliberately lax descriptor: it accepts anything, so every derived
      // case is accepted — the runner must report the leak, not a pass.
      final report = ZfaBoundaryFuzzRunner<Product>(
        descriptor: _LeakyDescriptor(),
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.5},
        ],
      ).run();
      expect(report.leakedCases, report.rows.length);
      expect(report.cleanCases, 0);
      expect(report.passed, isFalse);
    });

    test('a nullable Map field with a null seed is not leaked as a valid wrong-type', () {
      // `_wrongTypeFor(null)` returned `{}`, which is a VALID map — so the
      // wrong-type probe for a nullable Map field leaked instead of refusing.
      // The probe must be a non-map non-JSON sentinel the boundary refuses.
      final report = ZfaBoundaryFuzzRunner<Bag>(
        descriptor: BagDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'b1', 'label': 'x', 'meta': null},
        ],
        nullableFields: const <String>{'label', 'meta'},
      ).run();
      expect(report.rejected, isEmpty);
      final metaWrongType = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/meta' && row.probe.category == 'wrong-type',
      );
      expect(
        metaWrongType.refused,
        isTrue,
        reason: 'nullable Map null seed must refuse, not leak',
      );
      expect(report.leakedCases, 0);
      expect(report.passed, isTrue);
    });

    test(
      'an all-nullable entity skips the empty-document case (it is valid wire)',
      () {
        // When every field is nullable the empty document `{}` is VALID, so the
        // document-level probe must be skipped rather than reported as a leak.
        final report = ZfaBoundaryFuzzRunner<Opts>(
          descriptor: OptsDescriptor.instance,
          corpus: <Map<String, Object?>>[
            <String, Object?>{'a': 'x', 'b': 'y'},
          ],
          nullableFields: const <String>{'a', 'b'},
        ).run();
        expect(report.rejected, isEmpty);
        expect(
          report.rows.where(
            (row) =>
                row.probe.pointer == '/' &&
                row.probe.category == 'empty-document',
          ),
          isEmpty,
          reason: 'the empty-document case must not be probed for an all-nullable entity',
        );
        expect(report.leakedCases, 0);
        expect(report.passed, isTrue);
      },
    );

    test('a throwing fromWire on a malformed probe does not crash the run', () {
      // A boundary that throws instead of returning BoundaryErr on a wrong-type
      // value must not crash run(); the probe is refused, the run completes.
      final report = ZfaBoundaryFuzzRunner<Boom>(
        descriptor: BoomDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'b1', 'code': 'ok'},
        ],
      ).run();
      expect(report.rejected, isEmpty);
      expect(
        report.leakedCases,
        0,
        reason: 'a throwing boundary did not accept the malformed value',
      );
      expect(report.passed, isTrue);
    });

    test('wireNames remaps probes to the wire key, not the field name', () {
      // The fixture's field is named `id` but its wire key is `itemId`; without
      // the remap the runner would probe the wrong key. With wireNames the
      // missing-case must target/remove `itemId` and the run must pass.
      final report = ZfaBoundaryFuzzRunner<Renamed>(
        descriptor: RenamedDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'itemId': 'r1'},
        ],
        wireNames: const <String, String>{'id': 'itemId'},
      ).run();
      expect(report.rejected, isEmpty);
      final missing = report.rows.singleWhere(
        (row) =>
            row.probe.pointer == '/itemId' && row.probe.category == 'missing',
      );
      expect(missing.refused, isTrue);
      expect(missing.probe.wire.containsKey('itemId'), isFalse);
      expect(report.leakedCases, 0);
      expect(report.passed, isTrue);
    });
  });
}

/// A descriptor whose boundary accepts everything (ZFC-016 negative fixture).
final class _LeakyDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  _LeakyDescriptor();

  static const Product _entity = Product(id: 'p', name: 'n', price: 0);

  @override
  String get typeName => 'Product';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<ZorphyDescriptorField<Product, Object?>> get fields =>
      ProductDescriptor.instance.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      ProductDescriptor.instance.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Product entity) =>
      ProductDescriptor.instance.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => const BoundaryOk<Product>(_entity);

  @override
  Object principalKeyOf(Product entity) => entity.id;

  @override
  ZorphyDescriptorField<Product, Object?>? fieldByPath(String jsonPointer) =>
      ProductDescriptor.instance.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => base.compose(next);
}

/// A fixture entity with an object/map-typed field (ZFC-016 wrong-type probe).
///
/// Its `meta` field holds a `Map<String, Object?>`, so `{}` is a *valid* wire
/// value for it — the case the old fixed `{}` sentinel misclassified as a leak.
final class Bundle
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Bundle({required this.id, required this.meta});

  final String id;
  final Map<String, Object?> meta;

  Bundle copyWith({String? id, Map<String, Object?>? meta}) =>
      Bundle(id: id ?? this.id, meta: meta ?? this.meta);

  @override
  bool operator ==(Object other) =>
      other is Bundle && other.id == id && other.meta == meta;

  @override
  int get hashCode => Object.hash(id, Object.hashAll(meta.entries));

  @override
  String toString() => 'Bundle($id, $meta)';
}

/// A fixture entity with a nullable field (ZFC-016 null-seed wrong-type probe).
///
/// Its `body` field holds a `String?`, so a corpus seed may carry `null` for it
/// — the case where `_wrongTypeFor` has no runtime type to derive from and must
/// use its catch-all sentinel.
final class Note
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Note({required this.id, required this.body});

  final String id;
  final String? body;

  Note copyWith({String? id, String? body}) =>
      Note(id: id ?? this.id, body: body ?? this.body);

  @override
  bool operator ==(Object other) =>
      other is Note && other.id == id && other.body == body;

  @override
  int get hashCode => Object.hash(id, body);

  @override
  String toString() => 'Note($id, $body)';
}

/// A minimal patch over [Note] — the test double for a generated patch.
final class NotePatch implements ZorphyPatch<Note> {
  const NotePatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Note apply(Note target) => Note(
    id: changes['id'] as String? ?? target.id,
    body: changes.containsKey('body')
        ? changes['body'] as String?
        : target.body,
  );

  @override
  ZorphyPatch<Note> compose(covariant ZorphyPatch<Note> next) => next;

  @override
  ZorphyPatch<Note> invert(Note before) => const NotePatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor test double for [Note].
final class NoteDescriptor
    with SingleKeyDescriptorDoubles<Note>
    implements ZorphyEntityDescriptor<Note> {
  const NoteDescriptor();

  static const NoteDescriptor instance = NoteDescriptor();

  static final ZorphyDescriptorField<Note, Object?> _id =
      ZorphyDescriptorField<Note, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Note, Object?> _body =
      ZorphyDescriptorField<Note, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String?),
      );

  @override
  String get typeName => 'Note';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Note, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Note, Object?>> get fields =>
      <ZorphyDescriptorField<Note, Object?>>[_id, _body];

  @override
  ZorphyPatch<Note> diff(Note previous, Note next) =>
      NotePatch(<String, Object?>{'id': next.id, 'body': next.body});

  @override
  Note applyPatch(Note entity, ZorphyPatch<Note> patch) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(Note entity) => <String, Object?>{
    'id': entity.id,
    'body': entity.body,
  };

  @override
  ZorphyBoundaryResult<Note> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final id = raw['id'];
    final body = raw['body'];
    if (id is String && (body == null || body is String)) {
      return BoundaryOk<Note>(Note(id: id, body: body as String?));
    }
    return BoundaryErr<Note>(
      targetType: 'Note',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Note entity) => entity.id;

  @override
  ZorphyDescriptorField<Note, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Note> a, ZorphyPatch<Note> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Note> composePatches(
    ZorphyPatch<Note> base,
    ZorphyPatch<Note> next,
  ) => base.compose(next);
}

/// A minimal patch over [Bundle] — the test double for a generated patch.
final class BundlePatch implements ZorphyPatch<Bundle> {
  const BundlePatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Bundle apply(Bundle target) => Bundle(
    id: changes['id'] as String? ?? target.id,
    meta: (changes['meta'] as Map<String, Object?>?) ?? target.meta,
  );

  @override
  ZorphyPatch<Bundle> compose(covariant ZorphyPatch<Bundle> next) => next;

  @override
  ZorphyPatch<Bundle> invert(Bundle before) =>
      const BundlePatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor test double for [Bundle].
final class BundleDescriptor
    with SingleKeyDescriptorDoubles<Bundle>
    implements ZorphyEntityDescriptor<Bundle> {
  const BundleDescriptor();

  static const BundleDescriptor instance = BundleDescriptor();

  static final ZorphyDescriptorField<Bundle, Object?> _id =
      ZorphyDescriptorField<Bundle, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Bundle, Object?> _meta =
      ZorphyDescriptorField<Bundle, Object?>(
        'meta',
        (entity) => entity.meta,
        (entity, value) => entity.copyWith(meta: value as Map<String, Object?>),
      );

  @override
  String get typeName => 'Bundle';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Bundle, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Bundle, Object?>> get fields =>
      <ZorphyDescriptorField<Bundle, Object?>>[_id, _meta];

  @override
  ZorphyPatch<Bundle> diff(Bundle previous, Bundle next) =>
      BundlePatch(<String, Object?>{'id': next.id, 'meta': next.meta});

  @override
  Bundle applyPatch(Bundle entity, ZorphyPatch<Bundle> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Bundle entity) => <String, Object?>{
    'id': entity.id,
    'meta': entity.meta,
  };

  @override
  ZorphyBoundaryResult<Bundle> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final id = raw['id'];
    final meta = raw['meta'];
    if (id is String && meta is Map<String, Object?>) {
      return BoundaryOk<Bundle>(Bundle(id: id, meta: meta));
    }
    return BoundaryErr<Bundle>(
      targetType: 'Bundle',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Bundle entity) => entity.id;

  @override
  ZorphyDescriptorField<Bundle, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Bundle> a, ZorphyPatch<Bundle> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Bundle> composePatches(
    ZorphyPatch<Bundle> base,
    ZorphyPatch<Bundle> next,
  ) => base.compose(next);
}

/// A fixture entity with numeric and boolean fields (ZFC-016 sentinel probe).
///
/// Its `count` (num) and `flag` (bool) fields let a test pin the exact
/// wrong-type sentinel strings `_wrongTypeFor` derives for those kinds.
final class Reading
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Reading({required this.id, required this.count, required this.flag});

  final String id;
  final num count;
  final bool flag;

  Reading copyWith({String? id, num? count, bool? flag}) => Reading(
    id: id ?? this.id,
    count: count ?? this.count,
    flag: flag ?? this.flag,
  );

  @override
  bool operator ==(Object other) =>
      other is Reading &&
      other.id == id &&
      other.count == count &&
      other.flag == flag;

  @override
  int get hashCode => Object.hash(id, count, flag);

  @override
  String toString() => 'Reading($id, $count, $flag)';
}

/// A minimal patch over [Reading] — the test double for a generated patch.
final class ReadingPatch implements ZorphyPatch<Reading> {
  const ReadingPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Reading apply(Reading target) => Reading(
    id: changes['id'] as String? ?? target.id,
    count: (changes['count'] as num?) ?? target.count,
    flag: (changes['flag'] as bool?) ?? target.flag,
  );

  @override
  ZorphyPatch<Reading> compose(covariant ZorphyPatch<Reading> next) => next;

  @override
  ZorphyPatch<Reading> invert(Reading before) =>
      const ReadingPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The reflection-free descriptor test double for [Reading].
final class ReadingDescriptor
    with SingleKeyDescriptorDoubles<Reading>
    implements ZorphyEntityDescriptor<Reading> {
  const ReadingDescriptor();

  static const ReadingDescriptor instance = ReadingDescriptor();

  static final ZorphyDescriptorField<Reading, Object?> _id =
      ZorphyDescriptorField<Reading, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Reading, Object?> _count =
      ZorphyDescriptorField<Reading, Object?>(
        'count',
        (entity) => entity.count,
        (entity, value) => entity.copyWith(count: value as num),
      );

  static final ZorphyDescriptorField<Reading, Object?> _flag =
      ZorphyDescriptorField<Reading, Object?>(
        'flag',
        (entity) => entity.flag,
        (entity, value) => entity.copyWith(flag: value as bool),
      );

  @override
  String get typeName => 'Reading';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Reading, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Reading, Object?>> get fields =>
      <ZorphyDescriptorField<Reading, Object?>>[_id, _count, _flag];

  @override
  ZorphyPatch<Reading> diff(Reading previous, Reading next) => ReadingPatch(
    <String, Object?>{'id': next.id, 'count': next.count, 'flag': next.flag},
  );

  @override
  Reading applyPatch(Reading entity, ZorphyPatch<Reading> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Reading entity) => <String, Object?>{
    'id': entity.id,
    'count': entity.count,
    'flag': entity.flag,
  };

  @override
  ZorphyBoundaryResult<Reading> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final id = raw['id'];
    final count = raw['count'];
    final flag = raw['flag'];
    if (id is String && count is num && flag is bool) {
      return BoundaryOk<Reading>(Reading(id: id, count: count, flag: flag));
    }
    return BoundaryErr<Reading>(
      targetType: 'Reading',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Reading entity) => entity.id;

  @override
  ZorphyDescriptorField<Reading, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Reading> a,
    ZorphyPatch<Reading> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<Reading> composePatches(
    ZorphyPatch<Reading> base,
    ZorphyPatch<Reading> next,
  ) => base.compose(next);
}

/// A fixture with one required field and two nullable fields, one of them a
/// Map — the nullable-Map null-seed leak fixture (ZFC-016).
final class Bag
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Bag({required this.id, this.label, this.meta});

  final String id;
  final String? label;
  final Map<String, Object?>? meta;

  Bag copyWith({String? id, String? label, Map<String, Object?>? meta}) => Bag(
    id: id ?? this.id,
    label: label ?? this.label,
    meta: meta ?? this.meta,
  );

  @override
  bool operator ==(Object other) =>
      other is Bag &&
      other.id == id &&
      other.label == label &&
      _sameMap(other.meta, meta);

  @override
  int get hashCode => Object.hash(id, label, meta?.hashCode);

  static bool _sameMap(Map<String, Object?>? a, Map<String, Object?>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  String toString() => 'Bag($id, $label, $meta)';
}

/// The reflection-free descriptor double for [Bag]. `meta` is nullable and
/// map-typed, so the wrong-type probe for a `null` seed must be a non-map.
final class BagDescriptor
    with SingleKeyDescriptorDoubles<Bag>
    implements ZorphyEntityDescriptor<Bag> {
  const BagDescriptor();

  static const BagDescriptor instance = BagDescriptor();

  static final ZorphyDescriptorField<Bag, Object?> _id =
      ZorphyDescriptorField<Bag, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Bag, Object?> _label =
      ZorphyDescriptorField<Bag, Object?>(
        'label',
        (entity) => entity.label,
        (entity, value) => entity.copyWith(label: value as String?),
      );

  static final ZorphyDescriptorField<Bag, Object?> _meta =
      ZorphyDescriptorField<Bag, Object?>(
        'meta',
        (entity) => entity.meta,
        (entity, value) =>
            entity.copyWith(meta: value as Map<String, Object?>?),
      );

  @override
  String get typeName => 'Bag';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Bag, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Bag, Object?>> get fields =>
      <ZorphyDescriptorField<Bag, Object?>>[_id, _label, _meta];

  @override
  ZorphyPatch<Bag> diff(Bag previous, Bag next) => _BagPatch(<String, Object?>{
    'id': next.id,
    'label': next.label,
    'meta': next.meta,
  });

  @override
  Bag applyPatch(Bag entity, ZorphyPatch<Bag> patch) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(Bag entity) => <String, Object?>{
    'id': entity.id,
    'label': entity.label,
    'meta': entity.meta,
  };

  @override
  ZorphyBoundaryResult<Bag> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final id = raw['id'];
    final label = raw['label'];
    final meta = raw['meta'];
    final ok =
        id is String &&
        (label == null || label is String) &&
        (meta == null || meta is Map<String, Object?>);
    if (ok) {
      return BoundaryOk<Bag>(
        Bag(
          id: id,
          label: label as String?,
          meta: meta as Map<String, Object?>?,
        ),
      );
    }
    return BoundaryErr<Bag>(
      targetType: 'Bag',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Bag entity) => entity.id;

  @override
  ZorphyDescriptorField<Bag, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Bag> a, ZorphyPatch<Bag> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Bag> composePatches(
    ZorphyPatch<Bag> base,
    ZorphyPatch<Bag> next,
  ) => base.compose(next);
}

/// A minimal patch over [Bag].
final class _BagPatch implements ZorphyPatch<Bag> {
  const _BagPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Bag apply(Bag target) => Bag(
    id: changes['id'] as String? ?? target.id,
    label: changes.containsKey('label')
        ? changes['label'] as String?
        : target.label,
    meta: changes.containsKey('meta')
        ? changes['meta'] as Map<String, Object?>?
        : target.meta,
  );

  @override
  ZorphyPatch<Bag> compose(covariant ZorphyPatch<Bag> next) => next;

  @override
  ZorphyPatch<Bag> invert(Bag before) => const _BagPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// An entity whose every field is nullable — the all-nullable empty-document
/// fixture (ZFC-016).
final class Opts
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Opts({this.a, this.b});

  final String? a;
  final String? b;

  Opts copyWith({String? a, String? b}) => Opts(a: a ?? this.a, b: b ?? this.b);

  @override
  bool operator ==(Object other) =>
      other is Opts && other.a == a && other.b == b;

  @override
  int get hashCode => Object.hash(a, b);

  @override
  String toString() => 'Opts($a, $b)';
}

/// The reflection-free descriptor double for [Opts]: every field nullable, so
/// the empty document `{}` is valid wire.
final class OptsDescriptor
    with SingleKeyDescriptorDoubles<Opts>
    implements ZorphyEntityDescriptor<Opts> {
  const OptsDescriptor();

  static const OptsDescriptor instance = OptsDescriptor();

  static final ZorphyDescriptorField<Opts, Object?> _a =
      ZorphyDescriptorField<Opts, Object?>(
        'a',
        (entity) => entity.a,
        (entity, value) => entity.copyWith(a: value as String?),
      );

  static final ZorphyDescriptorField<Opts, Object?> _b =
      ZorphyDescriptorField<Opts, Object?>(
        'b',
        (entity) => entity.b,
        (entity, value) => entity.copyWith(b: value as String?),
      );

  @override
  String get typeName => 'Opts';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Opts, Object?> get principalKeyField => _a;

  @override
  List<ZorphyDescriptorField<Opts, Object?>> get fields =>
      <ZorphyDescriptorField<Opts, Object?>>[_a, _b];

  @override
  ZorphyPatch<Opts> diff(Opts previous, Opts next) =>
      _OptsPatch(<String, Object?>{'a': next.a, 'b': next.b});

  @override
  Opts applyPatch(Opts entity, ZorphyPatch<Opts> patch) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(Opts entity) => <String, Object?>{
    'a': entity.a,
    'b': entity.b,
  };

  @override
  ZorphyBoundaryResult<Opts> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final a = raw['a'];
    final b = raw['b'];
    final ok = (a == null || a is String) && (b == null || b is String);
    if (ok) {
      return BoundaryOk<Opts>(Opts(a: a as String?, b: b as String?));
    }
    return BoundaryErr<Opts>(
      targetType: 'Opts',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Opts entity) => entity.a ?? '';

  @override
  ZorphyDescriptorField<Opts, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Opts> a, ZorphyPatch<Opts> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Opts> composePatches(
    ZorphyPatch<Opts> base,
    ZorphyPatch<Opts> next,
  ) => base.compose(next);
}

/// A minimal patch over [Opts].
final class _OptsPatch implements ZorphyPatch<Opts> {
  const _OptsPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Opts apply(Opts target) => Opts(
    a: changes.containsKey('a') ? changes['a'] as String? : target.a,
    b: changes.containsKey('b') ? changes['b'] as String? : target.b,
  );

  @override
  ZorphyPatch<Opts> compose(covariant ZorphyPatch<Opts> next) => next;

  @override
  ZorphyPatch<Opts> invert(Opts before) =>
      const _OptsPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// A fixture whose boundary CRASHES (throws) instead of returning a typed
/// error on a wrong-type value — the throwing-`fromWire` fixture (ZFC-016).
final class Boom
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Boom({required this.id, required this.code});

  final String id;
  final String code;

  Boom copyWith({String? id, String? code}) =>
      Boom(id: id ?? this.id, code: code ?? this.code);

  @override
  bool operator ==(Object other) =>
      other is Boom && other.id == id && other.code == code;

  @override
  int get hashCode => Object.hash(id, code);

  @override
  String toString() => 'Boom($id, $code)';
}

/// The reflection-free descriptor double for [Boom]: a buggy boundary that
/// throws on a wrong-type value instead of refusing it.
final class BoomDescriptor
    with SingleKeyDescriptorDoubles<Boom>
    implements ZorphyEntityDescriptor<Boom> {
  const BoomDescriptor();

  static const BoomDescriptor instance = BoomDescriptor();

  static final ZorphyDescriptorField<Boom, Object?> _id =
      ZorphyDescriptorField<Boom, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Boom, Object?> _code =
      ZorphyDescriptorField<Boom, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String),
      );

  @override
  String get typeName => 'Boom';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Boom, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Boom, Object?>> get fields =>
      <ZorphyDescriptorField<Boom, Object?>>[_id, _code];

  @override
  ZorphyPatch<Boom> diff(Boom previous, Boom next) =>
      _BoomPatch(<String, Object?>{'id': next.id, 'code': next.code});

  @override
  Boom applyPatch(Boom entity, ZorphyPatch<Boom> patch) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(Boom entity) => <String, Object?>{
    'id': entity.id,
    'code': entity.code,
  };

  @override
  ZorphyBoundaryResult<Boom> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final id = raw['id'];
    final code = raw['code'];
    // The buggy boundary: a wrong-type value arrives and it throws instead of
    // returning a typed BoundaryErr.
    if (id is int || code is int) {
      throw StateError('boundary crashed on a wrong-type value');
    }
    if (id is String && code is String) {
      return BoundaryOk<Boom>(Boom(id: id, code: code));
    }
    return BoundaryErr<Boom>(
      targetType: 'Boom',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Boom entity) => entity.id;

  @override
  ZorphyDescriptorField<Boom, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Boom> a, ZorphyPatch<Boom> b) =>
      a.conflictingPaths(b);

  @override
  ZorphyPatch<Boom> composePatches(
    ZorphyPatch<Boom> base,
    ZorphyPatch<Boom> next,
  ) => base.compose(next);
}

/// A minimal patch over [Boom].
final class _BoomPatch implements ZorphyPatch<Boom> {
  const _BoomPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Boom apply(Boom target) => Boom(
    id: changes['id'] as String? ?? target.id,
    code: changes['code'] as String? ?? target.code,
  );

  @override
  ZorphyPatch<Boom> compose(covariant ZorphyPatch<Boom> next) => next;

  @override
  ZorphyPatch<Boom> invert(Boom before) =>
      const _BoomPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// A fixture whose field is named `id` but whose wire key is `itemId` — the
/// wireNames remap fixture (issue #669).
final class Renamed
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Renamed({required this.id});

  final String id;

  Renamed copyWith({String? id}) => Renamed(id: id ?? this.id);

  @override
  bool operator ==(Object other) => other is Renamed && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Renamed($id)';
}

/// The reflection-free descriptor double for [Renamed]: ZorphyDescriptorField.name is `id` but
/// the wire key is `itemId`.
final class RenamedDescriptor
    with SingleKeyDescriptorDoubles<Renamed>
    implements ZorphyEntityDescriptor<Renamed> {
  const RenamedDescriptor();

  static const RenamedDescriptor instance = RenamedDescriptor();

  static final ZorphyDescriptorField<Renamed, Object?> _id =
      ZorphyDescriptorField<Renamed, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  @override
  String get typeName => 'Renamed';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<Renamed, Object?> get principalKeyField => _id;

  @override
  List<ZorphyDescriptorField<Renamed, Object?>> get fields =>
      <ZorphyDescriptorField<Renamed, Object?>>[_id];

  @override
  ZorphyPatch<Renamed> diff(Renamed previous, Renamed next) =>
      _RenamedPatch(<String, Object?>{'itemId': next.id});

  @override
  Renamed applyPatch(Renamed entity, ZorphyPatch<Renamed> patch) =>
      patch.apply(entity);

  @override
  Map<String, Object?> toWire(Renamed entity) => <String, Object?>{
    'itemId': entity.id,
  };

  @override
  ZorphyBoundaryResult<Renamed> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    final itemId = raw['itemId'];
    if (itemId is String) {
      return BoundaryOk<Renamed>(Renamed(id: itemId));
    }
    return BoundaryErr<Renamed>(
      targetType: 'Renamed',
      violations: const <FieldViolation>[],
    );
  }

  @override
  Object principalKeyOf(Renamed entity) => entity.id;

  @override
  ZorphyDescriptorField<Renamed, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.replaceFirst('/', '');
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Renamed> a,
    ZorphyPatch<Renamed> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<Renamed> composePatches(
    ZorphyPatch<Renamed> base,
    ZorphyPatch<Renamed> next,
  ) => base.compose(next);
}

/// A minimal patch over [Renamed].
final class _RenamedPatch implements ZorphyPatch<Renamed> {
  const _RenamedPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Renamed apply(Renamed target) =>
      Renamed(id: changes['itemId'] as String? ?? target.id);

  @override
  ZorphyPatch<Renamed> compose(covariant ZorphyPatch<Renamed> next) => next;

  @override
  ZorphyPatch<Renamed> invert(Renamed before) =>
      const _RenamedPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}
