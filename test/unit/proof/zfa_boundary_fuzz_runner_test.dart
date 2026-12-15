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

    test('a null seed value derives the fallback wrong-type sentinel', () {
      // A field whose valid wire value is null: `_wrongTypeFor` cannot derive a
      // wrong type from null's (absent) runtime type, so it falls through to the
      // catch-all sentinel — a map, malformed for this string-typed field.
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
      expect(wrongType.probe.wire['body'], isA<Map<Object?, Object?>>());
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
  Field<Product, Object?> get principalKeyField =>
      ProductDescriptor.instance.principalKeyField;

  @override
  List<Field<Product, Object?>> get fields => ProductDescriptor.instance.fields;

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
  Field<Product, Object?>? fieldByPath(String jsonPointer) =>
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

  static final Field<Note, Object?> _id = Field<Note, Object?>(
    'id',
    (entity) => entity.id,
    (entity, value) => entity.copyWith(id: value as String),
  );

  static final Field<Note, Object?> _body = Field<Note, Object?>(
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
  Field<Note, Object?> get principalKeyField => _id;

  @override
  List<Field<Note, Object?>> get fields => <Field<Note, Object?>>[_id, _body];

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
  Field<Note, Object?>? fieldByPath(String jsonPointer) {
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

  static final Field<Bundle, Object?> _id = Field<Bundle, Object?>(
    'id',
    (entity) => entity.id,
    (entity, value) => entity.copyWith(id: value as String),
  );

  static final Field<Bundle, Object?> _meta = Field<Bundle, Object?>(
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
  Field<Bundle, Object?> get principalKeyField => _id;

  @override
  List<Field<Bundle, Object?>> get fields => <Field<Bundle, Object?>>[
    _id,
    _meta,
  ];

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
  Field<Bundle, Object?>? fieldByPath(String jsonPointer) {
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

  static final Field<Reading, Object?> _id = Field<Reading, Object?>(
    'id',
    (entity) => entity.id,
    (entity, value) => entity.copyWith(id: value as String),
  );

  static final Field<Reading, Object?> _count = Field<Reading, Object?>(
    'count',
    (entity) => entity.count,
    (entity, value) => entity.copyWith(count: value as num),
  );

  static final Field<Reading, Object?> _flag = Field<Reading, Object?>(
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
  Field<Reading, Object?> get principalKeyField => _id;

  @override
  List<Field<Reading, Object?>> get fields => <Field<Reading, Object?>>[
    _id,
    _count,
    _flag,
  ];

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
  Field<Reading, Object?>? fieldByPath(String jsonPointer) {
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
