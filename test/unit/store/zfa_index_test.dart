import 'package:test/test.dart';
import 'package:zuraffa_core/src/durable/store/zfa_index.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/single_key_descriptor_doubles.dart';
import '../../support/zorphy_polymorphic_doubles.dart';
import 'fixtures.dart';
import 'indexed_fixtures.dart';

// --- #670: fixtures for nested/delta path overlap ---

bool _sameMap(Map<String, Object?> a, Map<String, Object?> b) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

bool _sameList(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A test entity with a nested map (`current`) and a list (`tags`) so the store
/// can be driven with JSON-pointer paths that nest under a parent or nest
/// inside one — the shapes `prepareUpdates` used to skip by exact path
/// intersection (issue #670).
final class Doc
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Doc({required this.id, required this.current, required this.tags});

  final String id;
  final Map<String, Object?> current;
  final List<Object?> tags;

  Doc copyWith({
    String? id,
    Map<String, Object?>? current,
    List<Object?>? tags,
  }) => Doc(
    id: id ?? this.id,
    current: current ?? this.current,
    tags: tags ?? this.tags,
  );

  @override
  bool operator ==(Object other) =>
      other is Doc &&
      other.id == id &&
      _sameMap(other.current, current) &&
      _sameList(other.tags, tags);

  @override
  int get hashCode => Object.hash(
    id,
    Object.hashAllUnordered(
      current.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAll(tags),
  );

  @override
  String toString() => 'Doc($id, $current, $tags)';
}

/// A patch double over [Doc] carrying explicit `changedPaths`, so a test can
/// drive a wholesale parent replacement (`/current`) or a nested delta
/// (`/tags/0`) through the store without a generated patch type.
final class DocPatch implements ZorphyPatch<Doc> {
  DocPatch(this.changedPaths, this._apply);

  /// The patch paths, verbatim — the store trusts these to decide which
  /// indexes a patch can move.
  @override
  final Set<String> changedPaths;

  final Doc Function(Doc target) _apply;

  @override
  bool get isEmpty => changedPaths.isEmpty;

  @override
  bool get isNotEmpty => changedPaths.isNotEmpty;

  @override
  Doc apply(Doc target) => _apply(target);

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) => next;

  @override
  ZorphyPatch<Doc> invert(Doc before) => DocPatch(<String>{}, _identity);

  @override
  Map<String, Object?> toWire() => <String, Object?>{};

  static Doc _identity(Doc target) => target;
}

final class DocDescriptor
    with SingleKeyDescriptorDoubles<Doc>
    implements ZorphyEntityDescriptor<Doc> {
  DocDescriptor(this.indexes);

  @override
  final List<ZfaStoreIndex<Doc>> indexes;

  static final ZorphyDescriptorField<Doc, Object?> idField =
      ZorphyDescriptorField<Doc, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      );

  static final ZorphyDescriptorField<Doc, Object?> currentField =
      ZorphyDescriptorField<Doc, Object?>(
        'current',
        (entity) => entity.current,
        (entity, value) => entity.copyWith(
          current: Map<String, Object?>.from(value as Map<String, Object?>),
        ),
      );

  static final ZorphyDescriptorField<Doc, Object?> tagsField =
      ZorphyDescriptorField<Doc, Object?>(
        'tags',
        (entity) => entity.tags,
        (entity, value) =>
            entity.copyWith(tags: List<Object?>.from(value as List)),
      );

  /// The store-facing view of the nested accessor — indexes and query
  /// predicates take [ZorphyField], the descriptor schema takes [ZorphyDescriptorField].
  static final ZorphyField<Doc, Object?> observedAtMillisZ =
      ZorphyField<Doc, Object?>(
        name: 'observedAtMillis',
        jsonKey: 'observedAtMillis',
        pointer: '/current/observedAtMillis',
        get: (entity) => entity.current['observedAtMillis'],
        set: (entity, value) => entity.copyWith(
          current: <String, Object?>{
            ...entity.current,
            'observedAtMillis': value,
          },
        ),
      );

  static final ZorphyField<Doc, Object?> tagsZ = ZorphyField<Doc, Object?>(
    name: 'tags',
    jsonKey: 'tags',
    pointer: '/tags',
    get: (entity) => entity.tags,
    set: (entity, value) =>
        entity.copyWith(tags: List<Object?>.from(value as List)),
  );

  static final ZorphyField<Doc, Object?> currentZ = ZorphyField<Doc, Object?>(
    name: 'current',
    jsonKey: 'current',
    pointer: '/current',
    get: (entity) => entity.current,
    set: (entity, value) => entity.copyWith(
      current: Map<String, Object?>.from(value as Map<String, Object?>),
    ),
  );

  @override
  String get typeName => 'Doc';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire =>
      (Map<String, Object?> raw, int _) => raw;

  @override
  ZorphyDescriptorField<Doc, Object?> get principalKeyField => idField;

  @override
  Object principalKeyOf(Doc entity) => entity.id;

  @override
  List<ZorphyDescriptorField<Doc, Object?>> get fields =>
      <ZorphyDescriptorField<Doc, Object?>>[idField, currentField, tagsField];

  @override
  DocPatch diff(Doc previous, Doc next) => DocPatch(<String>{
    if (previous.current != next.current) '/current',
    if (previous.tags != next.tags) '/tags',
  }, (target) => target.copyWith(current: next.current, tags: next.tags));

  @override
  Doc applyPatch(Doc entity, ZorphyPatch<Doc> patch) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(Doc entity) => <String, Object?>{
    'id': entity.id,
    'current': entity.current,
    'tags': entity.tags,
  };

  @override
  ZorphyBoundaryResult<Doc> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => BoundaryOk<Doc>(
    Doc(
      id: raw['id']! as String,
      current: Map<String, Object?>.from(raw['current']! as Map),
      tags: List<Object?>.from(raw['tags']! as List),
    ),
  );

  @override
  ZorphyDescriptorField<Doc, Object?>? fieldByPath(String jsonPointer) {
    for (final field in fields) {
      if ('/${field.name}' == jsonPointer) return field;
    }
    return null;
  }

  @override
  Set<String> conflictingPaths(ZorphyPatch<Doc> a, ZorphyPatch<Doc> b) =>
      <String>{
        for (final path in a.changedPaths)
          if (b.changedPaths.any(
            (other) => zorphyConflictPath(path, other) != null,
          ))
            path,
      };

  @override
  ZorphyPatch<Doc> composePatches(
    ZorphyPatch<Doc> base,
    ZorphyPatch<Doc> next,
  ) => next;
}

/// A live evaluation counter for an effect: [count] is how many times the
/// node ran.
final class _Runs {
  int count = 0;
}

void main() {
  final owner = Object();
  late ZfaStore store;

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  ZfaStoreIndex<Product> nameIndex({bool unique = false}) =>
      zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
        unique: unique,
      );

  ZfaStoreIndex<Product> priceIndex({bool unique = false}) =>
      zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[ProductFields.price.asObject],
        unique: unique,
      );

  ZfaStoreIndex<Product> compositeIndex() => zfaStoreIndex<Product>(
    fields: <ZorphyField<Product, Object?>>[
      ProductFields.name.asObject,
      ProductFields.price.asObject,
    ],
  );

  ZfaStore newStore([List<ZfaStoreIndex<Product>> indexes = const []]) =>
      ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          IndexedProductDescriptor(indexes),
        ]),
        owner: owner,
      );

  _Runs track(void Function() read) {
    final runs = _Runs();
    ZfaEffect(owner, () {
      read();
      runs.count++;
    });
    return runs;
  }

  setUp(() {
    store = newStore();
  });

  group('ZfaStoreIndex', () {
    test('refuses an empty field list', () {
      expect(
        () => zfaStoreIndex<Product>(fields: const []),
        throwsA(
          isA<ArgumentError>()
              .having((error) => error.name, 'name', 'fields')
              .having(
                (error) => error.message,
                'message',
                'An index needs at least one field',
              ),
        ),
      );
    });

    test('name and paths follow the declared field order', () {
      final index = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          ProductFields.price.asObject,
          ProductFields.name.asObject,
        ],
      );
      expect(index.name, '/price+/name');
      expect(index.paths, <String>{'/price', '/name'});
    });

    test('valuesOf and tupleOf are the canonical component text', () {
      final index = compositeIndex();
      final entity = product('p1', name: 'A', price: 2);
      expect(index.valuesOf(entity), <Object?>['A', 2.0]);
      // Pin the literal canonical text. `tupleOf` is DEFINED as
      // `zfaIndexTupleKey(valuesOf(entity))`, so asserting that expression
      // back at itself can never fail.
      expect(index.tupleOf(entity), 's"A"\u0000i2');
    });

    test('numeric components share one namespace, matching ==', () {
      // The index is a candidate NARROW for a filter that compares with `==`,
      // so it must never be FINER than that comparison: `2 == 2.0` holds, and
      // an equality plan probing the int text would drop a stored double row.
      expect(zfaIndexTupleKey(<Object?>[2]), zfaIndexTupleKey(<Object?>[2.0]));
      expect(zfaIndexTupleKey(<Object?>[-0.0]), zfaIndexTupleKey(<Object?>[0]));
      expect(
        zfaIndexTupleKey(<Object?>[2]),
        isNot(zfaIndexTupleKey(<Object?>[2.5])),
        reason: 'a non-integral double is not equal to any int',
      );
      expect(
        zfaIndexTupleKey(<Object?>[2]),
        isNot(zfaIndexTupleKey(<Object?>['2'])),
        reason: 'the numeric namespace must not swallow a string',
      );
      expect(
        () => zfaIndexTupleKey(<Object?>[double.nan]),
        throwsA(isA<AppFailure>()),
        reason: 'a non-finite double still has no canonical form',
      );
    });
  });

  group('ZfaQuery.plan', () {
    test('an unfiltered query is a scan', () {
      final query = store.query<Product>(
        IndexedProductDescriptor([nameIndex()]),
      );
      expect(query.plan.isScan, isTrue);
      expect(query.plan.describe(), 'scan');
      expect(query.plan.toString(), 'scan');
    });

    test('a scan plan scores 0 instead of throwing', () {
      // The scan constructor is public, so `score` cannot assume an index.
      final scan = ZfaQueryPlan<Product>.scan(ProductDescriptor.instance);
      expect(scan.isScan, isTrue);
      expect(scan.score, 0);
    });

    test('a filter over a descriptor with no indexes is a scan', () {
      final plain = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
        owner: owner,
      );
      final query = plain
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.name.equals('A'));
      expect(query.plan.isScan, isTrue);
    });

    test('a filter no index can serve is a scan', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([nameIndex()]))
          .where(ProductFields.name.startsWith('A'));
      expect(query.plan.isScan, isTrue);
    });

    test('an equality on every component plans an equality index', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([compositeIndex()]))
          .where(
            ProductFields.name.equals('A').and(ProductFields.price.equals(2)),
          );
      expect(query.plan.isScan, isFalse);
      expect(query.plan.kind, ZfaIndexPlanKind.equality);
      expect(query.plan.values, <Object?>['A', 2.0]);
      expect(query.plan.describe(), 'index name, price (equality)');
    });

    test('an equality on a leading prefix plans a prefix index', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([compositeIndex()]))
          .where(ProductFields.name.equals('A'));
      expect(query.plan.kind, ZfaIndexPlanKind.prefix);
      expect(query.plan.values, <Object?>['A']);
      expect(query.plan.describe(), 'index name, price (prefix)');
    });

    test('a range on the first component plans a range index', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(ProductFields.price.greaterThan(2));
      expect(query.plan.kind, ZfaIndexPlanKind.range);
      expect(query.plan.values, isEmpty);
      expect(query.plan.describe(), 'index price (range)');
    });

    test('a lessThanOrEqual range plans an inclusive range index', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(ProductFields.price.lessThanOrEqual(2));
      expect(query.plan.kind, ZfaIndexPlanKind.range);
      expect(query.plan.values, isEmpty);
      expect(query.plan.describe(), 'index price (range)');
    });

    test('a prefix index beats a range index', () {
      final query = store
          .query<Product>(
            IndexedProductDescriptor([priceIndex(), compositeIndex()]),
          )
          .where(
            ProductFields.name
                .equals('A')
                .and(ProductFields.price.greaterThan(1)),
          );
      expect(query.plan.kind, ZfaIndexPlanKind.prefix);
      expect(query.plan.describe(), 'index name, price (prefix)');
    });

    test('a plan score ranks kind, then components, then uniqueness', () {
      final equality = store
          .query<Product>(IndexedProductDescriptor([nameIndex()]))
          .where(ProductFields.name.equals('A'))
          .plan;
      final prefix = store
          .query<Product>(IndexedProductDescriptor([compositeIndex()]))
          .where(ProductFields.name.equals('A'))
          .plan;
      final range = store
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(ProductFields.price.greaterThan(1))
          .plan;
      expect(equality.score, 310);
      expect(prefix.score, 210);
      expect(range.score, 100);
    });

    test('an equality index beats a range index', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([priceIndex(), nameIndex()]))
          .where(
            ProductFields.name
                .equals('A')
                .and(ProductFields.price.greaterThan(1)),
          );
      expect(query.plan.kind, ZfaIndexPlanKind.equality);
      expect(query.plan.describe(), 'index name (equality)');
    });

    test('a longer prefix beats a shorter one', () {
      final shortPrefix = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          ProductFields.name.asObject,
          ProductFields.id.asObject,
        ],
      );
      final longPrefix = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          ProductFields.name.asObject,
          ProductFields.price.asObject,
          ProductFields.id.asObject,
        ],
      );
      final query = store
          .query<Product>(IndexedProductDescriptor([shortPrefix, longPrefix]))
          .where(
            ProductFields.name.equals('A').and(ProductFields.price.equals(2)),
          );
      expect(query.plan.kind, ZfaIndexPlanKind.prefix);
      expect(query.plan.values, <Object?>['A', 2.0]);
      expect(query.plan.describe(), 'index name, price, id (prefix)');
    });

    test('a unique index wins an otherwise equal tie', () {
      final query = store
          .query<Product>(
            IndexedProductDescriptor([nameIndex(), nameIndex(unique: true)]),
          )
          .where(ProductFields.name.equals('A'));
      expect(query.plan.index!.unique, isTrue);
    });

    test('the first of two equally selective indexes wins', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([nameIndex(), priceIndex()]))
          .where(
            ProductFields.name.equals('A').and(ProductFields.price.equals(2)),
          );
      expect(query.plan.describe(), 'index name (equality)');
    });

    // ZorphyFilter is sealed, so an OR can only be built through its own
    // combinator; the planner must refuse it rather than narrow on one side.
    test('an OR is not narrowed', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([nameIndex()]))
          .where(
            ProductFields.name.equals('A').or(ProductFields.name.equals('B')),
          );
      expect(query.plan.isScan, isTrue);
    });

    test('an equality to null is still an equality', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([nameIndex()]))
          .where(
            ZorphyEquals<Product, Object?>(ProductFields.name.asObject, null),
          );
      expect(query.plan.kind, ZfaIndexPlanKind.equality);
      expect(query.plan.values, <Object?>[null]);
    });

    test('a later range bound overwrites an earlier one', () {
      final query = store
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(
            ProductFields.price
                .greaterThan(1)
                .and(ProductFields.price.greaterThan(5)),
          );
      expect(query.plan.acceptsRangeValue(3), isFalse);
      expect(query.plan.acceptsRangeValue(6), isTrue);
    });
  });

  group('ZfaQueryPlan.acceptsRangeValue', () {
    ZfaQueryPlan<Product> rangePlan(ZorphyFilter<Product> filter) => store
        .query<Product>(IndexedProductDescriptor([priceIndex()]))
        .where(filter)
        .plan;

    test('a scan accepts every value', () {
      final plan = ZfaQueryPlan<Product>.scan(
        IndexedProductDescriptor(const []),
      );
      expect(plan.acceptsRangeValue('anything'), isTrue);
    });

    test('an exclusive lower bound rejects its own value', () {
      final plan = rangePlan(ProductFields.price.greaterThan(2));
      expect(plan.acceptsRangeValue(2), isFalse);
      expect(plan.acceptsRangeValue(3), isTrue);
    });

    test('an inclusive lower bound accepts its own value', () {
      final plan = rangePlan(ProductFields.price.greaterThanOrEqual(2));
      expect(plan.acceptsRangeValue(2), isTrue);
      expect(plan.acceptsRangeValue(1), isFalse);
    });

    test('an exclusive upper bound rejects its own value', () {
      final plan = rangePlan(ProductFields.price.lessThan(5));
      expect(plan.acceptsRangeValue(6), isFalse);
      expect(plan.acceptsRangeValue(5), isFalse);
      expect(plan.acceptsRangeValue(4), isTrue);
    });

    test('an inclusive upper bound accepts its own value', () {
      final plan = rangePlan(ProductFields.price.lessThanOrEqual(5));
      expect(plan.acceptsRangeValue(5), isTrue);
      expect(plan.acceptsRangeValue(6), isFalse);
    });

    test('both bounds apply together', () {
      final plan = rangePlan(
        ProductFields.price
            .greaterThanOrEqual(2)
            .and(ProductFields.price.lessThan(5)),
      );
      expect(plan.acceptsRangeValue(1), isFalse);
      expect(plan.acceptsRangeValue(2), isTrue);
      expect(plan.acceptsRangeValue(4), isTrue);
      expect(plan.acceptsRangeValue(5), isFalse);
    });

    test('an incomparable value matches no bound', () {
      final plan = rangePlan(ProductFields.price.greaterThan(2));
      expect(plan.acceptsRangeValue(null), isFalse);
      expect(plan.acceptsRangeValue('x'), isFalse);
    });
  });

  group('store-maintained indexes', () {
    late ZfaStore indexed;
    late IndexedProductDescriptor descriptor;

    setUp(() {
      descriptor = IndexedProductDescriptor([nameIndex()]);
      indexed = newStore(descriptor.indexes);
    });

    test('an upsert is visible to an equality query', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all(),
        <Product>[product('p1', name: 'A')],
      );
    });

    test('an equality probe of the other numeric type finds the row', () {
      final priceDescriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        priceIndex(),
      ]);
      final priceStore = newStore(priceDescriptor.indexes);
      final stored = product('p1', price: 2.0);
      priceStore.upsert<Product>(priceDescriptor, stored);
      // The filter compares with `==` (2 == 2.0), so the index probe must too.
      final filter = ZorphyEquals<Product, Object?>(
        ProductFields.price.asObject,
        2,
      );
      expect(
        priceStore.query<Product>(priceDescriptor).where(filter).all(),
        <Product>[stored],
      );
      expect(
        priceStore
            .query<Product>(priceDescriptor)
            .where(ProductFields.price.equals(2.0))
            .all(),
        <Product>[stored],
      );
    });

    test('re-upserting the same key moves its tuple', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      indexed.upsert<Product>(descriptor, product('p1', name: 'B'));
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all(),
        isEmpty,
      );
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('B'))
            .all(),
        hasLength(1),
      );
    });

    test('re-upserting forgets the moved tuple and keeps the other', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      indexed.upsert<Product>(descriptor, product('p2', name: 'B'));
      final planA = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('A'))
          .plan;
      final planB = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('B'))
          .plan;
      expect(indexed.readCandidates(planA).map((entity) => entity.id), <String>[
        'p1',
      ]);

      indexed.upsert<Product>(descriptor, product('p1', name: 'C'));

      // The index itself must FORGET the old tuple. A query hides a stale
      // entry because it re-filters the candidate, so assert the raw
      // candidate set instead: a swapped forgetTuple argument order removes
      // nothing and leaves p1 under the old tuple.
      expect(
        indexed.readCandidates(planA),
        isEmpty,
        reason: 'the moved tuple is forgotten, not left stale',
      );
      expect(indexed.readCandidates(planB).map((entity) => entity.id), <String>[
        'p2',
      ], reason: 'the other stored tuple survives the forget');
    });

    test('a patch forgets the moved tuple and keeps the other', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      indexed.upsert<Product>(descriptor, product('p2', name: 'B'));
      final planA = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('A'))
          .plan;
      final planB = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('B'))
          .plan;

      indexed.patch<Product>(
        descriptor,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'C'}),
      );

      expect(
        indexed.readCandidates(planA),
        isEmpty,
        reason: 'the patched tuple is forgotten, not left stale',
      );
      expect(indexed.readCandidates(planB).map((entity) => entity.id), <String>[
        'p2',
      ], reason: 'the other stored tuple survives the forget');
    });

    test('a delete removes the key from the index', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      expect(indexed.delete<Product>(descriptor, 'p1'), isTrue);
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all(),
        isEmpty,
      );
    });

    test('a patch of an indexed field moves the tuple', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      indexed.patch<Product>(
        descriptor,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all(),
        isEmpty,
      );
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('B'))
            .all(),
        <Product>[product('p1', name: 'B')],
      );
    });

    test('a patch of an unindexed field updates no index', () {
      final calls = <int>[0];
      final counting = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          countingNameField(calls).asObject,
        ],
      );
      final watcherStore = newStore(<ZfaStoreIndex<Product>>[counting]);
      final countingDescriptor = IndexedProductDescriptor(
        <ZfaStoreIndex<Product>>[counting],
      );
      watcherStore.upsert<Product>(
        countingDescriptor,
        product('p1', name: 'A'),
      );
      calls[0] = 0;
      watcherStore.patch<Product>(
        countingDescriptor,
        'p1',
        const ProductPatch(<String, Object?>{'price': 4.0}),
      );
      expect(calls[0], 0, reason: 'an untouched index is never read');
    });

    test('a batch keeps every index consistent', () {
      indexed.batch((batch) {
        batch.upsert<Product>(descriptor, product('p1', name: 'A'));
        batch.upsert<Product>(descriptor, product('p2', name: 'B'));
        batch.patch<Product>(
          descriptor,
          'p1',
          const ProductPatch(<String, Object?>{'name': 'C'}),
        );
        batch.delete<Product>(descriptor, 'p2');
      });
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A'))
            .all(),
        isEmpty,
      );
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('C'))
            .all(),
        <Product>[product('p1', name: 'C')],
      );
      expect(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('B'))
            .all(),
        isEmpty,
      );
    });

    test('a refused index value leaves the row unwritten and un-notified', () {
      final priceDescriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        priceIndex(),
      ]);
      final store = newStore(priceDescriptor.indexes);
      expect(
        () => store.upsert<Product>(
          priceDescriptor,
          product('p1', price: double.nan),
        ),
        throwsA(isA<AppFailure>()),
      );
      expect(
        store.read<Product>(priceDescriptor, 'p1'),
        isNull,
        reason: 'a refused value must not leave the row stored',
      );
      expect(store.revision, 0, reason: 'nothing was applied or notified');
    });

    test('a refused patched index value leaves the row and revision', () {
      final priceDescriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        priceIndex(),
      ]);
      final store = newStore(priceDescriptor.indexes);
      final original = product('p1', price: 1.0);
      store.upsert<Product>(priceDescriptor, original);
      final revision = store.revision;
      expect(
        () => store.patch<Product>(
          priceDescriptor,
          'p1',
          const ProductPatch(<String, Object?>{'price': double.nan}),
        ),
        throwsA(isA<AppFailure>()),
      );
      expect(
        store.read<Product>(priceDescriptor, 'p1'),
        original,
        reason: 'a refused patch must not leave the row written',
      );
      expect(store.revision, revision, reason: 'nothing was notified');
    });

    test('a batch that fails mid-apply does not flush its touches later', () {
      final two = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        nameIndex(),
        priceIndex(),
      ]);
      final store = newStore(two.indexes);
      final plan = store
          .query<Product>(two)
          .where(ProductFields.name.equals('A'))
          .plan;
      final runs = track(() => store.watchPlan(plan));
      expect(runs.count, 1);
      expect(
        () => store.batch((batch) {
          batch.upsert<Product>(two, product('p1', name: 'A', price: 1.0));
          batch.upsert<Product>(
            two,
            product('p2', name: 'B', price: double.nan),
          );
        }),
        throwsA(isA<AppFailure>()),
      );
      expect(runs.count, 1, reason: 'a failed batch notifies nothing');
      store.upsert<Product>(two, product('p3', name: 'C', price: 2.0));
      expect(
        runs.count,
        1,
        reason:
            'touches queued by the failed batch must not flush later as '
            'spurious notifications',
      );
    });

    test('a descriptor hot-swapped to a different index set reconciles', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A', price: 1.0));
      final priceDescriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        priceIndex(),
      ]);
      expect(
        indexed
            .query<Product>(priceDescriptor)
            .where(ProductFields.price.equals(1.0))
            .all(),
        <Product>[product('p1', name: 'A', price: 1.0)],
        reason: 'the cached handles must follow the descriptor declarations',
      );
    });

    test('an unchanged index set is not rebuilt on every mutation', () {
      final calls = <int>[0];
      final counting = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          countingNameField(calls).asObject,
        ],
      );
      final countingDescriptor = IndexedProductDescriptor(
        <ZfaStoreIndex<Product>>[counting],
      );
      final store = newStore(<ZfaStoreIndex<Product>>[counting]);
      store.upsert<Product>(countingDescriptor, product('p1', name: 'A'));
      calls[0] = 0;
      store.upsert<Product>(countingDescriptor, product('p2', name: 'B'));
      expect(
        calls[0],
        1,
        reason:
            'only the new row is canonicalized, once; a rebuild would '
            're-read the stored row too',
      );
    });

    test('a touched tuple is canonicalized once per mutation', () {
      final calls = <int>[0];
      final counting = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          countingNameField(calls).asObject,
        ],
      );
      final countingDescriptor = IndexedProductDescriptor(
        <ZfaStoreIndex<Product>>[counting],
      );
      final store = newStore(<ZfaStoreIndex<Product>>[counting]);
      store.upsert<Product>(countingDescriptor, product('p1', name: 'A'));
      calls[0] = 0;
      store.upsert<Product>(countingDescriptor, product('p1', name: 'B'));
      expect(
        calls[0],
        2,
        reason:
            'one tuple for the previous row, one for the next; validation '
            'and maintenance share them instead of canonicalizing twice',
      );
    });

    test('a descriptor hot-swapped to a superset reconciles', () {
      final name = nameIndex();
      final narrow = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[name]);
      final store = newStore(narrow.indexes);
      store.upsert<Product>(narrow, product('p1', name: 'A', price: 1.0));
      final wider = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        nameIndex(),
        priceIndex(),
      ]);
      expect(
        store
            .query<Product>(wider)
            .where(ProductFields.price.equals(1.0))
            .all(),
        hasLength(1),
        reason: 'a length-only difference must still rebuild the handles',
      );
    });

    test('a descriptor hot-swapped to no indexes drops the handles', () {
      final calls = <int>[0];
      final counting = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          countingNameField(calls).asObject,
        ],
      );
      final indexedDescriptor = IndexedProductDescriptor(
        <ZfaStoreIndex<Product>>[counting],
      );
      final store = newStore(indexedDescriptor.indexes);
      store.upsert<Product>(indexedDescriptor, product('p1', name: 'A'));
      calls[0] = 0;
      store.upsert<Product>(
        ProductDescriptor.instance,
        product('p2', name: 'B'),
      );
      expect(
        calls[0],
        0,
        reason: 'a descriptor declaring no index maintains none',
      );
      expect(
        store
            .query<Product>(indexedDescriptor)
            .where(ProductFields.name.equals('B'))
            .all(),
        hasLength(1),
        reason:
            'swapping the index back repopulates from the stored rows '
            'instead of reusing handles that missed the plain writes',
      );
    });

    test('a descriptor hot-swapped in populates from the stored rows', () {
      final plain = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
        owner: owner,
      );
      plain.upsert<Product>(
        ProductDescriptor.instance,
        product('p1', name: 'A'),
      );
      final query = plain
          .query<Product>(IndexedProductDescriptor([nameIndex()]))
          .where(ProductFields.name.equals('A'));
      expect(query.all(), <Product>[product('p1', name: 'A')]);
    });

    test('a composite index serves an exact tuple and a prefix', () {
      final composite = IndexedProductDescriptor([compositeIndex()]);
      final compositeStore = newStore(composite.indexes);
      compositeStore.upsert<Product>(
        composite,
        product('p1', name: 'A', price: 1),
      );
      compositeStore.upsert<Product>(
        composite,
        product('p2', name: 'A', price: 2),
      );
      compositeStore.upsert<Product>(
        composite,
        product('p3', name: 'B', price: 1),
      );

      List<String> ids(List<Product> rows) =>
          rows.map((row) => row.id).toList()..sort();

      expect(
        ids(
          compositeStore
              .query<Product>(composite)
              .where(
                ProductFields.name
                    .equals('A')
                    .and(ProductFields.price.equals(2)),
              )
              .all(),
        ),
        <String>['p2'],
      );
      expect(
        ids(
          compositeStore
              .query<Product>(composite)
              .where(ProductFields.name.equals('A'))
              .all(),
        ),
        <String>['p1', 'p2'],
      );
    });

    test('a range query returns only the rows inside its bounds', () {
      final ranged = IndexedProductDescriptor([priceIndex()]);
      final rangedStore = newStore(ranged.indexes);
      for (final price in <double>[1, 2, 3, 4]) {
        rangedStore.upsert<Product>(ranged, product('p$price', price: price));
      }
      final rows = rangedStore
          .query<Product>(ranged)
          .where(
            ProductFields.price
                .greaterThanOrEqual(2)
                .and(ProductFields.price.lessThan(4)),
          )
          .all();
      expect(rows.map((row) => row.price).toList()..sort(), <double>[2, 3]);
    });

    test('two indexes on one type both stay current', () {
      final both = IndexedProductDescriptor([nameIndex(), priceIndex()]);
      final bothStore = newStore(both.indexes);
      bothStore.upsert<Product>(both, product('p1', name: 'A', price: 1));
      bothStore.patch<Product>(
        both,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B', 'price': 2.0}),
      );
      expect(
        bothStore
            .query<Product>(both)
            .where(
              ProductFields.name.equals('B').and(ProductFields.price.equals(2)),
            )
            .all(),
        hasLength(1),
      );
    });

    test('a point query over 100,000 entities matches only the candidate', () {
      final calls = <int>[0];
      final counting = zfaStoreIndex<Product>(
        fields: <ZorphyField<Product, Object?>>[
          countingNameField(calls).asObject,
        ],
      );
      final big = newStore(<ZfaStoreIndex<Product>>[counting]);
      final bigDescriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        counting,
      ]);
      for (var i = 0; i < 100000; i++) {
        big.upsert<Product>(
          bigDescriptor,
          Product(id: 'p$i', name: 'n$i', price: 1),
        );
        // Incremental maintenance: an upsert reads only the new row's tuple.
        // A guard mutant that rebuilds the handles re-reads every stored row
        // and grows this quadratically, and the synchronous loop cannot be
        // interrupted by the test timeout (#399) — this bound turns that
        // 15-minute hang into an immediate failure.
        expect(calls[0], lessThanOrEqualTo(i + 2));
      }
      calls[0] = 0;
      final matches = big
          .query<Product>(bigDescriptor)
          .where(countingNameField(calls).equals('n500'))
          .all();
      expect(matches, hasLength(1));
      expect(matches.single.id, 'p500');
      expect(calls[0], 1, reason: 'filter.matches runs on the match only');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('all and allScoped agree with the indexed evaluation', () {
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
      indexed.upsert<Product>(descriptor, product('p2', name: 'B'));
      final query = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('A'));
      expect(query.all(), <Product>[product('p1', name: 'A')]);
      expect(query.allScoped(), <Product>[product('p1', name: 'A')]);
    });
  });

  group('narrowed watchQuery', () {
    late ZfaStore indexed;
    late IndexedProductDescriptor descriptor;

    setUp(() {
      descriptor = IndexedProductDescriptor([nameIndex()]);
      indexed = newStore(descriptor.indexes);
      indexed.upsert<Product>(descriptor, product('p1', name: 'A'));
    });

    test('ignores mutations outside its candidate set', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      indexed.upsert<Product>(descriptor, product('p2', name: 'B'));
      expect(runs.count, 1, reason: 'an outside key must not re-evaluate');

      indexed.patch<Product>(
        descriptor,
        'p2',
        const ProductPatch(<String, Object?>{'price': 2.0}),
      );
      expect(
        runs.count,
        1,
        reason: 'an outside non-indexed change is invisible',
      );

      indexed.patch<Product>(
        descriptor,
        'p1',
        const ProductPatch(<String, Object?>{'price': 3.0}),
      );
      expect(runs.count, 2, reason: 'a candidate key change re-evaluates');
    });

    test('re-evaluates when a key enters or leaves the candidate set', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      indexed.upsert<Product>(descriptor, product('p2', name: 'A'));
      expect(runs.count, 2, reason: 'entering the tuple re-evaluates');
      expect(watched.value, hasLength(2));

      indexed.patch<Product>(
        descriptor,
        'p2',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(runs.count, 3, reason: 'leaving the tuple re-evaluates');
      expect(watched.value, <Product>[product('p1', name: 'A')]);
    });

    test('a patch that moves a key INTO the candidate set re-evaluates', () {
      // Nothing matches 'B' yet, so the watch subscribes to the 'B' tuple
      // revision and to no key: only the tuple touch of the patch can wake
      // it when p1 is patched into 'B'.
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('B')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);
      expect(watched.value, isEmpty);

      indexed.patch<Product>(
        descriptor,
        'p1',
        const ProductPatch(<String, Object?>{'name': 'B'}),
      );
      expect(runs.count, 2, reason: 'the patch tuple touch must notify');
      expect(watched.value, <Product>[product('p1', name: 'B')]);
    });

    test('an upsert that moves a candidate out re-evaluates through its key '
        'stamp alone', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      // The replaced key is a candidate key, so its own key revision — which
      // every mutation stamps — is what re-runs the watch; the tuple touch
      // of the removal would add nothing.
      indexed.upsert<Product>(descriptor, product('p1', name: 'B'));
      expect(runs.count, 2, reason: 'the replaced key is a candidate');
      expect(watched.value, isEmpty);
    });

    test('a delete of a candidate re-evaluates through its key stamp '
        'alone', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      indexed.delete<Product>(descriptor, 'p1');
      expect(runs.count, 2, reason: 'the deleted key is a candidate');
      expect(watched.value, isEmpty);
    });

    test('starts empty and follows the first insert', () {
      final empty = newStore(descriptor.indexes);
      final watched = empty.watchQuery(
        empty.query<Product>(descriptor).where(ProductFields.name.equals('A')),
      );
      expect(watched.value, isEmpty);
      empty.upsert<Product>(descriptor, product('p1', name: 'A'));
      expect(watched.value, hasLength(1));
    });

    test('a prefix plan follows the index scope', () {
      final composite = IndexedProductDescriptor([compositeIndex()]);
      final compositeStore = newStore(composite.indexes);
      compositeStore.upsert<Product>(
        composite,
        product('p1', name: 'A', price: 1),
      );
      final watched = compositeStore.watchQuery(
        compositeStore
            .query<Product>(composite)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      compositeStore.upsert<Product>(
        composite,
        product('p2', name: 'A', price: 2),
      );
      expect(runs.count, 2);
      expect(watched.value, hasLength(2));
    });

    test('a scan watch keeps the type scope', () {
      final plain = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
        owner: owner,
      );
      plain.upsert<Product>(ProductDescriptor.instance, product('p1'));
      final watched = plain.watchQuery(
        plain.query<Product>(ProductDescriptor.instance),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);
      plain.upsert<Product>(ProductDescriptor.instance, product('p2'));
      expect(runs.count, 2);
    });

    test('a batch that moves a key into the candidate set re-evaluates', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      final runs = track(() => watched.value);
      expect(runs.count, 1);

      indexed.batch((batch) {
        batch.upsert<Product>(descriptor, product('p2', name: 'A'));
      });
      expect(runs.count, 2, reason: 'the batch tuple change must notify');
      expect(watched.value, hasLength(2));
    });

    test('allScoped stays type-scoped even when the plan uses an index', () {
      final query = indexed
          .query<Product>(descriptor)
          .where(ProductFields.name.equals('A'));
      final runs = track(() => query.allScoped());
      expect(runs.count, 1);

      // An outside key of the same type: the candidate set does not move, but
      // allScoped is documented as type-scoped, so it must still recompute.
      indexed.upsert<Product>(descriptor, product('p2', name: 'B'));
      expect(runs.count, 2);
    });

    test('dispose publishes the emptied store to an indexed watch', () {
      final watched = indexed.watchQuery(
        indexed
            .query<Product>(descriptor)
            .where(ProductFields.name.equals('A')),
      );
      indexed.dispose();
      expect(watched.value, isEmpty);
    });

    test('dispose publishes to a prefix-plan watch too', () {
      final composite = IndexedProductDescriptor([compositeIndex()]);
      final compositeStore = newStore(composite.indexes);
      compositeStore.upsert<Product>(
        composite,
        product('p1', name: 'A', price: 1),
      );
      final watched = compositeStore.watchQuery(
        compositeStore
            .query<Product>(composite)
            .where(ProductFields.name.equals('A')),
      );
      compositeStore.dispose();
      expect(watched.value, isEmpty);
    });
  });

  group('zorphyConflictPath overlap in prepareUpdates (#670)', () {
    ZfaStoreIndex<Doc> observedAtMillisIndex() => zfaStoreIndex<Doc>(
      fields: <ZorphyField<Doc, Object?>>[DocDescriptor.observedAtMillisZ],
    );

    ZfaStoreIndex<Doc> tagsIndex() => zfaStoreIndex<Doc>(
      fields: <ZorphyField<Doc, Object?>>[DocDescriptor.tagsZ],
    );

    ZfaStore newDocStore(DocDescriptor descriptor) => ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
      owner: Object(),
    );

    Doc doc(String id, {Map<String, Object?>? current, List<Object?>? tags}) =>
        Doc(
          id: id,
          current: current ?? <String, Object?>{'observedAtMillis': 100},
          tags: tags ?? <Object?>['a'],
        );

    test('a List-valued equality holding a Map takes the map tuple-form branch '
        '(277/278)', () {
      final descriptor = DocDescriptor(<ZfaStoreIndex<Doc>>[tagsIndex()]);
      final store = newDocStore(descriptor);
      store.upsert<Doc>(descriptor, doc('d1', tags: <Object?>['a']));
      // Planning an indexed equality whose value is a List containing a Map
      // runs the List branch (zfa_index.dart:276), which recurses into the
      // element and hits the Map branch (277-278) of _zfaHasIndexTupleForm
      // before deciding the tuple is canonical for the index probe.
      final result = store
          .query<Doc>(descriptor)
          .where(
            DocDescriptor.tagsZ.equals(<Object?>[
              <String, Object?>{'a': 1},
            ]),
          )
          .all();
      expect(result, isA<List<Doc>>());
    });

    test('a wholesale parent replacement over a nested index path updates the index', () {
      final descriptor = DocDescriptor(<ZfaStoreIndex<Doc>>[
        observedAtMillisIndex(),
        tagsIndex(),
      ]);
      final store = newDocStore(descriptor);
      store.upsert<Doc>(descriptor, doc('d1'));
      store.patch<Doc>(
        descriptor,
        'd1',
        DocPatch(
          <String>{'/current'},
          (target) => target.copyWith(
            current: <String, Object?>{'observedAtMillis': 200},
          ),
        ),
      );

      // the new tuple holds the key (no missed maintenance):
      expect(
        store
            .query<Doc>(descriptor)
            .where(DocDescriptor.observedAtMillisZ.equals(200))
            .all(),
        <Doc>[
          doc('d1', current: <String, Object?>{'observedAtMillis': 200}),
        ],
      );
      // the old tuple does not (no phantom key):
      expect(
        store
            .query<Doc>(descriptor)
            .where(DocDescriptor.observedAtMillisZ.equals(100))
            .all(),
        isEmpty,
      );
      // deleting leaves no phantom key on the maintained nested index:
      expect(store.delete<Doc>(descriptor, 'd1'), isTrue);
      expect(
        store
            .query<Doc>(descriptor)
            .where(DocDescriptor.observedAtMillisZ.equals(200))
            .all(),
        isEmpty,
      );
    });

    test(
      'a nested/delta patch under a parent index path updates the index',
      () {
        final descriptor = DocDescriptor(<ZfaStoreIndex<Doc>>[tagsIndex()]);
        final store = newDocStore(descriptor);
        final oldTags = <Object?>['a'];
        final newTags = <Object?>['b'];
        store.upsert<Doc>(descriptor, doc('d1', tags: oldTags));
        store.patch<Doc>(
          descriptor,
          'd1',
          DocPatch(<String>{
            '/tags/0',
          }, (target) => target.copyWith(tags: newTags)),
        );

        // The new tuple holds the key (no missed maintenance), probed with the
        // row's own list instance: a list equality probe matches the stored
        // instance (a fresh equal list does not — pre-existing, unrelated to
        // #670).
        expect(
          store
              .query<Doc>(descriptor)
              .where(DocDescriptor.tagsZ.equals(newTags))
              .all(),
          <Doc>[doc('d1', tags: newTags)],
        );
        // The old tuple does not (no phantom key):
        expect(
          store
              .query<Doc>(descriptor)
              .where(DocDescriptor.tagsZ.equals(oldTags))
              .all(),
          isEmpty,
        );
      },
    );
  });

  group('#687 non-canonical index values (#687)', () {
    test('a NaN equality on an indexed field returns [] instead of throwing key.unsupported', () {
      final indexed = newStore([priceIndex()]);
      indexed.upsert<Product>(
        IndexedProductDescriptor([priceIndex()]),
        product('p1', price: 1.5),
      );
      indexed.upsert<Product>(
        IndexedProductDescriptor([priceIndex()]),
        product('p2', price: 2.5),
      );
      final query = indexed
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(ProductFields.price.equals(double.nan));
      // Before the fix this planned an equality index on NaN and the tuple
      // lookup threw key.unsupported; the scan must answer [] instead.
      expect(
        query.all(),
        isEmpty,
        reason:
            'a NaN equality matches nothing and must not throw key.unsupported',
      );
      expect(query.count(), 0);
    });

    test('an Infinity equality likewise returns []', () {
      final indexed = newStore([priceIndex()]);
      indexed.upsert<Product>(
        IndexedProductDescriptor([priceIndex()]),
        product('p1', price: 1.5),
      );
      final query = indexed
          .query<Product>(IndexedProductDescriptor([priceIndex()]))
          .where(ProductFields.price.equals(double.infinity));
      expect(query.all(), isEmpty);
      expect(query.count(), 0);
    });

    test(
      'a normal equality on the index still resolves (negative control)',
      () {
        final indexed = newStore([priceIndex()]);
        indexed.upsert<Product>(
          IndexedProductDescriptor([priceIndex()]),
          product('p1', price: 1.5),
        );
        indexed.upsert<Product>(
          IndexedProductDescriptor([priceIndex()]),
          product('p2', price: 2.5),
        );
        final query = indexed
            .query<Product>(IndexedProductDescriptor([priceIndex()]))
            .where(ProductFields.price.equals(2.5));
        expect(query.all(), [product('p2', price: 2.5)]);
      },
    );

    test(
      'a map-valued equality on an indexed field plans and answers the row',
      () {
        final mapIndex = zfaStoreIndex<Doc>(
          fields: <ZorphyField<Doc, Object?>>[DocDescriptor.currentZ],
        );
        final descriptor = DocDescriptor(<ZfaStoreIndex<Doc>>[mapIndex]);
        final docStore = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
          owner: owner,
        );
        final matchCurrent = <String, Object?>{'a': 1};
        final match = Doc(
          id: 'd1',
          current: matchCurrent,
          tags: <Object?>['x'],
        );
        docStore.upsert<Doc>(descriptor, match);
        docStore.upsert<Doc>(
          descriptor,
          Doc(
            id: 'd2',
            current: <String, Object?>{'b': 2},
            tags: <Object?>['y'],
          ),
        );
        final result = docStore
            .query<Doc>(descriptor)
            .where(DocDescriptor.currentZ.equals(matchCurrent))
            .all();
        expect(result, <Doc>[match]);
      },
    );
  });

  group('index identity by field pointers, not name (#687)', () {
    test('a hot-swap keeping the index name but changing the field rebuilds the handle', () {
      // Both indexes are named 'x' but read different fields (/name vs
      // /price) in the same bucket. A name-only _sameIndexes would keep the
      // stale /name handle and mis-answer a /price query.
      final descByNameX = IndexedProductDescriptor(<ZorphyIndex<Product>>[
        ZorphyIndex<Product>.define(
          name: 'x',
          fields: <ZorphyField<Product, Object?>>[ProductFields.name.asObject],
        ),
      ]);
      final descByPriceX = IndexedProductDescriptor(<ZorphyIndex<Product>>[
        ZorphyIndex<Product>.define(
          name: 'x',
          fields: <ZorphyField<Product, Object?>>[ProductFields.price.asObject],
        ),
      ]);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          descByNameX,
          descByPriceX,
        ]),
        owner: owner,
      );
      store.upsert<Product>(descByNameX, product('p1', name: 'a', price: 1.0));
      // warm the 'x' handle through the /name index
      expect(
        store
            .query<Product>(descByNameX)
            .where(ProductFields.name.equals('a'))
            .all(),
        hasLength(1),
      );
      // now query through the descriptor whose 'x' is the /price index:
      // the /price handle must be rebuilt, not the stale /name handle.
      expect(
        store
            .query<Product>(descByPriceX)
            .where(ProductFields.price.equals(1.0))
            .all(),
        [product('p1', name: 'a', price: 1.0)],
        reason:
            'the price-index handle must be rebuilt, not the stale '
            'name-index one',
      );
    });
  });
}
