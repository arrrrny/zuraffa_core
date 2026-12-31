import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'composite_key_fixtures.dart';

/// A bad key for a composite descriptor: a composite identity must be a
/// `Map<String, Object?>` of its components, so a `List` is refused with
/// `key.unsupported` before it can address a row.
Map<String, Object?> _compositeKey() => <String, Object?>{
  'sellerId': 's1',
  'sku': 'S1',
};

void main() {
  late ZfaStore store;

  setUp(() {
    store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        KeyedDescriptor.instance,
        SellerProductDescriptor.instance,
      ]),
    );
  });

  group(
    'bad key: Result variant answers Err, the throwing original throws',
    () {
      test('composite descriptor given a List key', () {
        // Populate the bucket so the original's preflight is reached, as in the
        // reported scenario: the row exists for the type and the bad key is the
        // principal key of the read.
        store.upsert<SellerProduct>(
          SellerProductDescriptor.instance,
          SellerProduct(key: _compositeKey(), title: 'Lamp'),
        );

        final result = store.readResult<SellerProduct>(
          SellerProductDescriptor.instance,
          <String>['sellerId', 'sku'],
        );
        expect(result, isA<Err<SellerProduct?, AppFailure>>());
        expect(
          (result as Err<SellerProduct?, AppFailure>).failure.code,
          'key.unsupported',
        );

        final scopedResult = store.readScopedResult<SellerProduct>(
          SellerProductDescriptor.instance,
          <String>['sellerId', 'sku'],
        );
        expect(scopedResult, isA<Err<SellerProduct?, AppFailure>>());
        expect(
          (scopedResult as Err<SellerProduct?, AppFailure>).failure.code,
          'key.unsupported',
        );

        expect(
          () => store.read<SellerProduct>(
            SellerProductDescriptor.instance,
            <String>['sellerId', 'sku'],
          ),
          throwsA(
            isA<AppFailure>().having(
              (AppFailure failure) => failure.code,
              'code',
              'key.unsupported',
            ),
          ),
        );
      });

      test('scalar descriptor given a non-finite double', () {
        store.upsert<Keyed>(
          KeyedDescriptor.instance,
          const Keyed(key: 'k1', label: 'v1'),
        );

        final result = store.readResult<Keyed>(
          KeyedDescriptor.instance,
          double.nan,
        );
        expect(result, isA<Err<Keyed?, AppFailure>>());
        expect(
          (result as Err<Keyed?, AppFailure>).failure.code,
          'key.unsupported',
        );

        final scopedResult = store.readScopedResult<Keyed>(
          KeyedDescriptor.instance,
          double.nan,
        );
        expect(scopedResult, isA<Err<Keyed?, AppFailure>>());
        expect(
          (scopedResult as Err<Keyed?, AppFailure>).failure.code,
          'key.unsupported',
        );

        expect(
          () => store.read<Keyed>(KeyedDescriptor.instance, double.nan),
          throwsA(
            isA<AppFailure>().having(
              (AppFailure failure) => failure.code,
              'code',
              'key.unsupported',
            ),
          ),
        );
      });

      test(
        'readScoped and watchDocument keep throwing the original failure',
        () {
          store.upsert<Keyed>(
            KeyedDescriptor.instance,
            const Keyed(key: 'k1', label: 'v1'),
          );

          expect(
            () => store.readScoped<Keyed>(KeyedDescriptor.instance, double.nan),
            throwsA(
              isA<AppFailure>().having(
                (AppFailure failure) => failure.code,
                'code',
                'key.unsupported',
              ),
            ),
          );
          expect(
            () => store.watchDocument<Keyed>(
              KeyedDescriptor.instance,
              double.nan,
            ),
            throwsA(
              isA<AppFailure>().having(
                (AppFailure failure) => failure.code,
                'code',
                'key.unsupported',
              ),
            ),
          );
        },
      );
    },
  );

  group('watchDocumentResult refuses before subscribing', () {
    test('composite List key answers Err and never emits', () {
      final refused = store.watchDocumentResult<SellerProduct>(
        SellerProductDescriptor.instance,
        <String>['sellerId', 'sku'],
      );
      expect(refused, isA<Err<ZfaWatch<SellerProduct?>, AppFailure>>());
      expect(
        (refused as Err<ZfaWatch<SellerProduct?>, AppFailure>).failure.code,
        'key.unsupported',
      );
    });

    test('bad key answers Err and leaves the store usable', () {
      final refused = store.watchDocumentResult<Keyed>(
        KeyedDescriptor.instance,
        double.nan,
      );
      expect(refused, isA<Err<ZfaWatch<Keyed?>, AppFailure>>());
      expect(
        (refused as Err<ZfaWatch<Keyed?>, AppFailure>).failure.code,
        'key.unsupported',
      );

      // The refused call minted no watch and touched no state: a good-key
      // watch still answers Ok with the right value.
      store.upsert<Keyed>(
        KeyedDescriptor.instance,
        const Keyed(key: 'k1', label: 'v1'),
      );
      final good = store.watchDocumentResult<Keyed>(
        KeyedDescriptor.instance,
        'k1',
      );
      expect(good, isA<Ok<ZfaWatch<Keyed?>, AppFailure>>());
      expect(
        (good as Ok<ZfaWatch<Keyed?>, AppFailure>).value.value,
        const Keyed(key: 'k1', label: 'v1'),
      );
      good.fold(
        (watch) => watch.dispose(),
        (failure) => fail('unexpected Err: ${failure.code}'),
      );
    });
  });

  group('good-key equivalence with the originals', () {
    test('read / readScoped / watchDocument agree with their *Result variants', () {
      const original = Keyed(key: 'k1', label: 'v1');
      store.upsert<Keyed>(KeyedDescriptor.instance, original);

      final read = store.read<Keyed>(KeyedDescriptor.instance, 'k1');
      final readResult = store.readResult<Keyed>(
        KeyedDescriptor.instance,
        'k1',
      );
      expect(readResult, isA<Ok<Keyed?, AppFailure>>());
      expect((readResult as Ok<Keyed?, AppFailure>).value, original);
      expect(read, original);

      final scoped = store.readScoped<Keyed>(KeyedDescriptor.instance, 'k1');
      final scopedResult = store.readScopedResult<Keyed>(
        KeyedDescriptor.instance,
        'k1',
      );
      expect(scopedResult, isA<Ok<Keyed?, AppFailure>>());
      expect((scopedResult as Ok<Keyed?, AppFailure>).value, original);
      expect(scoped, original);

      final watch = store.watchDocument<Keyed>(KeyedDescriptor.instance, 'k1');
      final watchResult = store.watchDocumentResult<Keyed>(
        KeyedDescriptor.instance,
        'k1',
      );
      expect(watchResult, isA<Ok<ZfaWatch<Keyed?>, AppFailure>>());
      final resultWatch =
          (watchResult as Ok<ZfaWatch<Keyed?>, AppFailure>).value;
      expect(watch.value, original);
      expect(resultWatch.value, original);

      // The Result watch is reactive like the original: a re-upsert of the key
      // republishes through its effect.
      const updated = Keyed(key: 'k1', label: 'v2');
      store.upsert<Keyed>(KeyedDescriptor.instance, updated);
      expect(watch.value, updated);
      expect(resultWatch.value, updated);

      watch.dispose();
      resultWatch.dispose();
    });

    test('a good key on an empty bucket reads Ok(null) like the original', () {
      expect(store.read<Keyed>(KeyedDescriptor.instance, 'missing'), isNull);
      final result = store.readResult<Keyed>(
        KeyedDescriptor.instance,
        'missing',
      );
      expect(result, isA<Ok<Keyed?, AppFailure>>());
      expect((result as Ok<Keyed?, AppFailure>).value, isNull);
    });
  });
}
