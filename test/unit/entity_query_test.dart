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
}
