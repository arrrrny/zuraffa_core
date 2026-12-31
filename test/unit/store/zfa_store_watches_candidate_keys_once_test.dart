import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'fixtures.dart';
import 'indexed_fixtures.dart';

/// A live evaluation counter for an effect: [count] is how many times the
/// node ran.
final class _Runs {
  int count = 0;
}

/// The body of the method named by [signature] in [source], braces balanced.
String _methodBody(String source, String signature) {
  final start = source.indexOf(signature);
  if (start == -1) throw StateError('method $signature not found');
  final open = source.indexOf('{', start);
  if (open == -1) throw StateError('no body for $signature');
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final c = source[i];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return source.substring(open, i + 1);
    }
  }
  throw StateError('unbalanced braces for $signature');
}

void main() {
  final owner = Object();

  Product product(String id, {String name = 'A', double price = 1}) =>
      Product(id: id, name: name, price: price);

  ZfaStoreIndex<Product> priceIndex() => zfaStoreIndex<Product>(
    fields: <ZorphyField<Product, Object?>>[ProductFields.price.asObject],
  );

  ZfaStore newStore(List<ZfaStoreIndex<Product>> indexes) => ZfaStore(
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

  group('ZfaStoreWatches.watchCandidates — #710', () {
    test('watchCandidates evaluates candidateKeys(plan) exactly once', () {
      // The defect is a pure-function double evaluation: the output is
      // identical with one call or two, so no output-only test can mask it.
      // This pins the implementation plan — bind the candidate keys once and
      // resolve the entities from that single bound set — so the second
      // evaluation cannot return.
      final source = File('lib/src/durable/store/zfa_store_watches.dart')
          .readAsStringSync();
      final body = _methodBody(source, 'Iterable<T> watchCandidates');

      final binding = RegExp(
        r'final\s+keys\s*=\s*_store\._indexes\.candidateKeys\(plan\)\s*;',
      );
      final matches = binding.allMatches(body);
      expect(
        matches,
        hasLength(1),
        reason:
            'watchCandidates must bind _store._indexes.candidateKeys(plan) '
            'exactly once (issue #710: "Bind final keys = … ;")',
      );

      // Everything after the binding is the index path: it must subscribe the
      // bound keys and resolve entities from them — no second evaluation,
      // not even through the candidatesOf helper.
      final after = body.substring(matches.first.end);
      expect(
        after.contains('candidateKeys('),
        isFalse,
        reason: 'a second candidateKeys evaluation follows the binding',
      );
      expect(
        after.contains('candidatesOf<T>(plan)'),
        isFalse,
        reason:
            'the index path must resolve from the bound keys, not '
            're-evaluate through candidatesOf',
      );
      expect(
        RegExp(r'for\s*\(\s*final\s+key\s+in\s+keys\s*\)').hasMatch(after),
        isTrue,
        reason: 'the subscribe loop must iterate the bound keys',
      );
    });

    test('watchPlan returns exactly the plan candidates and follows them', () {
      // Behavioral guard for the refactor: the bind-once rewrite must not
      // change which entities a watched plan selects or when it re-evaluates.
      final descriptor = IndexedProductDescriptor(<ZfaStoreIndex<Product>>[
        priceIndex(),
      ]);
      final store = newStore(descriptor.indexes);
      store.upsert<Product>(descriptor, product('p1', price: 1.0));
      store.upsert<Product>(descriptor, product('p2', price: 2.0));

      final plan = store
          .query<Product>(descriptor)
          .where(ProductFields.price.equals(1.0))
          .plan;

      late List<Product> seen;
      final runs = track(() {
        seen = store.watchPlan(plan).toList();
      });
      expect(runs.count, 1);
      expect(seen.map((p) => p.id).toSet(), {'p1'});

      // A matching insertion is picked up by the watched plan.
      store.upsert<Product>(descriptor, product('p3', price: 1.0));
      expect(runs.count, greaterThan(1));
      expect(seen.map((p) => p.id).toSet(), {'p1', 'p3'});

      // A non-matching insertion never appears in the watched result — even
      // if the plan re-evaluates, the answer stays correct.
      store.upsert<Product>(descriptor, product('p4', price: 3.0));
      expect(seen.map((p) => p.id).toSet(), {
        'p1',
        'p3',
      }, reason: 'a non-matching candidate must never enter the result');
      expect(seen.map((p) => p.id).toSet(), isNot(contains('p2')));
    });
  });
}
