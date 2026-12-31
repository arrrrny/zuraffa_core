import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/single_key_descriptor_doubles.dart';
import 'fixtures.dart';

/// A [ProductDescriptor] double that counts principal-key computations in
/// [counts], to prove a sort tie-break computes each entity's principal at
/// most once (issue #714). Every member delegates to [ProductDescriptor] and
/// only [principalKeyOf] observes; the store's own write-time bucketing is
/// excluded by resetting [counts] after seeding.
final class _CountingProductDescriptor
    with SingleKeyDescriptorDoubles<Product>
    implements ZorphyEntityDescriptor<Product> {
  _CountingProductDescriptor(this.counts);

  final List<int> counts;

  ProductDescriptor get _base => ProductDescriptor.instance;

  @override
  Object principalKeyOf(Product entity) {
    counts[0]++;
    return _base.principalKeyOf(entity);
  }

  @override
  String get typeName => _base.typeName;

  @override
  int get schemaVersion => _base.schemaVersion;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => _base.migrateWire;

  @override
  Field<Product, Object?> get principalKeyField => _base.principalKeyField;

  @override
  List<Field<Product, Object?>> get fields => _base.fields;

  @override
  ZorphyPatch<Product> diff(Product previous, Product next) =>
      _base.diff(previous, next);

  @override
  Product applyPatch(Product entity, ZorphyPatch<Product> patch) =>
      _base.applyPatch(entity, patch);

  @override
  Map<String, Object?> toWire(Product entity) => _base.toWire(entity);

  @override
  ZorphyBoundaryResult<Product> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => _base.fromWire(raw, mode: mode);

  @override
  Field<Product, Object?>? fieldByPath(String jsonPointer) =>
      _base.fieldByPath(jsonPointer);

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<Product> a,
    ZorphyPatch<Product> b,
  ) => _base.conflictingPaths(a, b);

  @override
  ZorphyPatch<Product> composePatches(
    ZorphyPatch<Product> base,
    ZorphyPatch<Product> next,
  ) => _base.composePatches(base, next);
}

void main() {
  late ZfaStore store;
  final owner = Object();

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
      owner: owner,
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p1', name: 'Apple', price: 3),
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p2', name: 'Banana', price: 1),
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p3', name: 'Cherry', price: 2),
    );
  });

  group('ZfaQuery', () {
    test('all returns every entity when unfiltered', () {
      final query = store.query<Product>(ProductDescriptor.instance);
      expect(query.all(), hasLength(3));
    });

    test('where filters by a typed predicate', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(2));
      expect(query.all().map((p) => p.id), <String>['p2']);
    });

    test('a second where conjoins with the first', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.greaterThan(1))
          .where(ProductFields.price.lessThan(3));
      // The conjunction keeps only Cherry (2). A replacing `where` would drop
      // the first filter and answer Banana (1).
      expect(query.all().map((p) => p.id), <String>['p3']);
    });

    test('where filters by a lessThanOrEqual bound', () {
      // The inclusive upper bound (ZorphyLessThanOrEqual) builds a different
      // index constraint than the exclusive lessThan; an executed query with
      // it must include the equal price.
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThanOrEqual(2));
      expect(query.all().map((p) => p.id).toList(), <String>['p2', 'p3']);
    });

    test('where with a predicate that matches nothing is empty', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(0));
      expect(query.all(), isEmpty);
    });

    test('orderBy sorts ascending by a field', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.asc());
      expect(query.all().map((p) => p.price), <double>[1, 2, 3]);
    });

    test('orderBy sorts descending by a field', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.desc());
      expect(query.all().map((p) => p.price), <double>[3, 2, 1]);
    });

    test('where and orderBy compose', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.name.startsWith('C'))
          .orderBy(ProductFields.price.desc());
      expect(query.all().map((p) => p.id), <String>['p3']);
    });

    test('multiple orderBy calls apply in sequence', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.desc())
          .orderBy(ProductFields.name.asc());
      // The last sort (name asc) is the primary ordering.
      expect(query.all().map((p) => p.name), <String>[
        'Apple',
        'Banana',
        'Cherry',
      ]);
    });

    test('all returns an unmodifiable list', () {
      final query = store.query<Product>(ProductDescriptor.instance);
      expect(
        () => query.all().add(const Product(id: 'x', name: 'X', price: 0)),
        throwsUnsupportedError,
      );
    });

    test('re-runs an effect when the store changes', () {
      final query = store
          .query<Product>(ProductDescriptor.instance)
          .where(ProductFields.price.lessThan(2));
      var runs = 0;
      ZfaEffect(owner, () {
        query.all();
        runs++;
      });
      expect(runs, 1);
      store.upsert<Product>(
        ProductDescriptor.instance,
        const Product(id: 'p4', name: 'Date', price: 1),
      );
      expect(runs, 2);
    });
  });

  group('principal tie-break caching (issue #714)', () {
    test('a full tie-break computes each entity principal once', () {
      final counts = <int>[0];
      final descriptor = _CountingProductDescriptor(counts);
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]),
        owner: Object(),
      );
      const n = 40;
      for (var i = 0; i < n; i++) {
        store.upsert<Product>(
          descriptor,
          Product(id: 'p$i', name: 'n$i', price: 0), // full tie on the sort key
        );
      }
      counts[0] = 0; // drop the store's write-time bucketing from the count
      final ordered = store
          .query<Product>(descriptor)
          .orderBy(ProductFields.price.asc())
          .all();
      expect(ordered, hasLength(n), reason: 'no row dropped');
      expect(
        counts[0],
        n,
        reason: 'each entity principal computed once, not once per comparison',
      );
    });

    test('tied rows still order by the canonical principal key, none dropped', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
        owner: Object(),
      );
      final ids = <String>['p10', 'p9', 'p2', 'p1', 'p30', 'p0'];
      for (final id in ids) {
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: id, name: 'x', price: 5), // all tied on the sort key
        );
      }
      final ordered = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.asc())
          .all();
      // The appended principal key orders by its canonical text: `s"<id>"`, so
      // the expected order is the ids sorted by that text — computed here
      // independently of the implementation.
      final expected = ids.toList()
        ..sort((a, b) => 's${jsonEncode(a)}'.compareTo('s${jsonEncode(b)}'));
      expect(ordered.map((p) => p.id), expected);
    });

    test('a tied top-k page keeps every row and paginates without overlap', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
        owner: Object(),
      );
      for (var i = 0; i < 12; i++) {
        store.upsert<Product>(
          ProductDescriptor.instance,
          Product(id: 'p$i', name: 'n$i', price: 7), // all tied
        );
      }
      final ordered = store
          .query<Product>(ProductDescriptor.instance)
          .orderBy(ProductFields.price.asc())
          .limit(4);
      final seen = <String>[];
      List<Product> page = ordered.all();
      var pages = 0;
      while (page.isNotEmpty) {
        expect(pages++, lessThan(12));
        seen.addAll(page.map((p) => p.id));
        page = ordered.after(page.last).all();
      }
      expect(
        seen.toSet(),
        hasLength(12),
        reason: 'no row dropped or duplicated',
      );
      expect(seen, hasLength(12));
    });
  });
}
