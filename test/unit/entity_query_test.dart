import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Covers the canonical `EntityQuery` (issue #598) so the new runtime source
/// stays at 100% line coverage and its mutants stay killable.
void main() {
  group('EntityQuery', () {
    test('defaults to empty params and null paging', () {
      const query = EntityQuery();
      expect(query.params, isEmpty);
      expect(query.limit, isNull);
      expect(query.offset, isNull);
    });

    test('carries params, limit and offset', () {
      const query = EntityQuery(
        params: {'id': 'r-1', 'active': true},
        limit: 10,
        offset: 20,
      );
      expect(query.params, {'id': 'r-1', 'active': true});
      expect(query.limit, 10);
      expect(query.offset, 20);
    });

    test(
      'is a const value: equal const arguments canonicalize to one instance',
      () {
        const a = EntityQuery(params: {'id': 'x'}, limit: 5);
        const b = EntityQuery(params: {'id': 'x'}, limit: 5);
        expect(identical(a, b), isTrue);
      },
    );
  });

  group('EntityQuery value equality (#693)', () {
    test('deep-equal params with different insertion orders are equal and share a hashCode', () {
      const a = EntityQuery(
        params: {
          'x': 1,
          'nested': {
            'p': [1, 2],
          },
          'list': [1, 2],
        },
      );
      const b = EntityQuery(
        params: {
          'nested': {
            'p': [1, 2],
          },
          'list': [1, 2],
          'x': 1,
        },
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('params differing in a nested value are not equal', () {
      const a = EntityQuery(
        params: {
          'nested': {
            'p': [1, 2],
          },
        },
      );
      const b = EntityQuery(
        params: {
          'nested': {
            'p': [1, 3],
          },
        },
      );
      expect(a, isNot(b));
    });

    test('params differing in list order are not equal', () {
      const a = EntityQuery(
        params: {
          'list': [1, 2],
        },
      );
      const b = EntityQuery(
        params: {
          'list': [2, 1],
        },
      );
      expect(a, isNot(b));
    });

    test('a map with a different entry count is not equal', () {
      const a = EntityQuery(params: {'a': 1, 'b': 2});
      const b = EntityQuery(params: {'a': 1});
      expect(a, isNot(b));
    });

    test('a list with a different length is not equal', () {
      const a = EntityQuery(
        params: {
          'l': [1, 2],
        },
      );
      const b = EntityQuery(
        params: {
          'l': [1],
        },
      );
      expect(a, isNot(b));
    });

    test('a set-valued param compares as an unordered collection', () {
      const a = EntityQuery(
        params: {
          's': <String>{'a', 'b'},
        },
      );
      const b = EntityQuery(
        params: {
          's': <String>{'b', 'a'},
        },
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('a set missing an element is not equal', () {
      const a = EntityQuery(
        params: {
          's': <String>{'a', 'b'},
        },
      );
      const b = EntityQuery(
        params: {
          's': <String>{'a', 'c'},
        },
      );
      expect(a, isNot(b));
    });

    test('a primitive mismatch is not equal', () {
      const a = EntityQuery(params: {'id': 'r-1'});
      const b = EntityQuery(params: {'id': 'r-2'});
      expect(a, isNot(b));
    });

    test('identical params instances are equal without deep comparison', () {
      final params = <String, Object?>{'k': 'v'};
      final a = EntityQuery(params: params);
      final b = EntityQuery(params: params);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('equal queries dedupe in a Set', () {
      final a = EntityQuery(params: {'k': 'v'});
      final b = EntityQuery(params: {'k': 'v'});
      expect(a, b);
      expect({a, b}.length, 1);
    });

    test('toString renders the query readably', () {
      const q = EntityQuery(params: {'id': 'r-1'}, limit: 10, offset: 20);
      expect(q.toString(), contains('id'));
      expect(q.toString(), contains('r-1'));
      expect(q.toString(), contains('limit: 10'));
      expect(q.toString(), contains('offset: 20'));
    });

    test('a map with the same count but a different key is not equal', () {
      const a = EntityQuery(params: {'x': 1, 'y': 2});
      const b = EntityQuery(params: {'x': 1, 'z': 2});
      expect(a, isNot(b));
    });

    test('a set with a different cardinality is not equal', () {
      const a = EntityQuery(
        params: {
          's': <String>{'a', 'b'},
        },
      );
      const b = EntityQuery(
        params: {
          's': <String>{'a'},
        },
      );
      expect(a, isNot(b));
    });
  });
}
