import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../store/fixtures.dart';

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

    test('the document-level case is a non-document probe', () {
      final document = runner().run().rows.first.probe;
      expect(document.pointer, '/');
      expect(document.category, 'not-a-document');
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
final class _LeakyDescriptor implements ZorphyEntityDescriptor<Product> {
  _LeakyDescriptor();

  static const Product _entity = Product(id: 'p', name: 'n', price: 0);

  @override
  String get typeName => 'Product';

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
  ZorphyBoundaryResult<Product> fromWire(Map<String, Object?> raw) =>
      const BoundaryOk<Product>(_entity);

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
