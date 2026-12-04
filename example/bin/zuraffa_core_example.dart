/// A runnable tour of the `zuraffa_core` public surface.
///
/// Every section exercises real kernel code and asserts its outcome, so the
/// program is a test as much as a demo: it exits non-zero the moment the
/// kernel stops behaving the way this README claims.
///
///     cd example && dart pub get && dart run
library;

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core_example/product.dart';

/// A generated `@ZorphyIntent`; declared here because the example runs
/// without a codegen step.
final class LoadPriceIntent implements ZorphyIntentBase {
  const LoadPriceIntent(this.sku);

  final String sku;
}

/// One unit of behaviour: the intent in, the price out. `execute` is the only
/// method a use case implements — `call` owns the cancellation checkpoint.
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  const LoadPriceUseCase();

  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async =>
      switch (intent.sku) {
        'SKU-1' => 12.5,
        _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
      };
}

/// A pipeline handler: the use case's outcome as a typed [Result], which is
/// the shape every [ZfaHandler] returns. `call` already returns a `Result`
/// (zuraffa_core#73), so it is returned directly — no re-wrapping.
Future<Result<double, AppFailure>> loadPrice(
  LoadPriceIntent intent,
  ZfaContext ctx,
) => const LoadPriceUseCase().call(intent, ctx);

/// A pipeline layer that records the pass it intercepted.
final class RecordingMiddleware
    implements ZfaMiddleware<LoadPriceIntent, double> {
  const RecordingMiddleware(this.trace);

  final List<String> trace;

  @override
  Future<Result<double, AppFailure>> intercept(
    LoadPriceIntent input,
    ZfaContext context,
    ZfaNext<LoadPriceIntent, double> next,
  ) {
    trace.add('recording');
    return next(input, context);
  }
}

/// Normalizes `raw` at the trust boundary: an `int` is an age, anything else
/// is a typed failure — never a raw exception.
Result<int, AppFailure> parseAge(Object? raw) => switch (raw) {
  final int age when age >= 0 => Result.ok(age),
  final Object? value => Result.err(
    AppFailure.boundaryViolation(
      message: 'age must be a non-negative int, got $value',
      violations: const <FieldViolation>[],
    ),
  ),
};

Future<void> main() async {
  _resultAndFailure();
  await _useCase();
  _signals();
  _store();
  await _pipeline();
  _proof();

  print('all example checks passed');
}

void _resultAndFailure() {
  print('== Result / AppFailure ==');

  final ok = parseAge(41);
  print(
    ok.fold((age) => 'age=$age', (failure) => 'failed: ${failure.message}'),
  );

  final err = parseAge('forty-one');
  final message = err.fold(
    (age) => 'age=$age',
    (failure) => 'failed: ${failure.message}',
  );
  print(message);

  // The union is sealed: this switch is exhaustive with no default arm.
  final shape = switch (ok) {
    Ok<int, AppFailure>() => 'Ok',
    Err<int, AppFailure>() => 'Err',
  };

  _check(shape == 'Ok', 'Ok shape');
  _check(message.contains('non-negative'), 'Err carries the typed message');
  _check(parseAge(-1) is Err<int, AppFailure>, 'a negative age is a typed Err');
  _check(
    parseAge(-1).fold((_) => false, (failure) => !failure.isRetryable),
    'a boundary violation is not retryable',
  );
}

Future<void> _useCase() async {
  print('== Use case ==');

  final ctx = ZfaContext.root();
  final useCase = const LoadPriceUseCase();

  final price = (await useCase.call(const LoadPriceIntent('SKU-1'), ctx)).fold(
    (value) => value,
    (failure) => throw StateError('unexpected failure: ${failure.message}'),
  );
  print('loaded SKU-1 -> $price');
  _check(price == 12.5, 'the use case returned the price');

  // A cancelled context unwinds with a typed failure before `execute` runs.
  final cancelled = ZfaContext.root();
  cancelled.cancellation.cancel();
  // `call` returns the typed abort as an Err rather than throwing (#73).
  final outcome = await useCase.call(const LoadPriceIntent('SKU-1'), cancelled);
  final caught = outcome.fold<Object?>((_) => null, (failure) => failure);
  print('cancelled -> ${caught.runtimeType}');
  _check(
    caught is CancelledFailure,
    'a cancelled context returns a typed failure',
  );
}

void _signals() {
  print('== Signals ==');

  final owner = Object();
  final cart = ZfaSignal<int>(owner, 2);
  final total = ZfaComputed<double>(owner, () => cart.value * 12.5);

  final seen = <double>[];
  ZfaEffect(owner, () => seen.add(total.value));

  zfaBatch(() {
    cart.value = 3;
    cart.value = 4;
  });

  print('total: ${total.value}');
  _check(seen.length == 2, 'a batch produced one flush, not two');
  _check(seen.last == 50.0, 'the computed recomputed to 50.0');

  // The store is observable the same way: a read inside a computed makes it
  // recompute when the store mutates.
  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry, owner: owner);
  final count = ZfaComputed<int>(
    owner,
    () => store.readAll(Product.descriptor).length,
  );
  _check(count.value == 0, 'an empty store reads zero');
  store.upsert(
    Product.descriptor,
    const Product(id: 'p1', name: 'Lamp', price: 40),
  );
  _check(count.value == 1, 'the computed saw the store mutation');
}

void _store() {
  print('== Store ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);

  store.upsert(
    Product.descriptor,
    const Product(id: 'p1', name: 'Lamp', price: 40),
  );
  store.upsert(
    Product.descriptor,
    const Product(id: 'p2', name: 'Desk', price: 220),
  );

  final cheap = store
      .query(Product.descriptor)
      .where(ProductFields.price.lessThan(100))
      .orderBy(ProductFields.price.asc())
      .all();
  print(cheap.map((product) => product.name).toList());
  _check(
    cheap.length == 1 && cheap.single.name == 'Lamp',
    'query filters and sorts',
  );

  print(store.read(Product.descriptor, 'p2')?.name);
  _check(store.read(Product.descriptor, 'p2')?.name == 'Desk', 'read by key');

  // Documents write back through the store, never in place.
  final document = store.document(Product.descriptor, 'p2');
  document.patch(const ProductPatch(<String, Object?>{'price': 199.0}));
  _check(
    document.value?.price == 199.0,
    'a document patches through the store',
  );
  _check(
    store.read(Product.descriptor, 'p2')?.price == 199.0,
    'the store saw the patch',
  );

  // The descriptor is the reflection-free seam: wire in, wire out, and a
  // mistyped payload becomes a boundary error rather than a TypeError.
  final wire = Product.descriptor.toWire(cheap.single);
  print(wire);
  final decoded = Product.descriptor.fromWire(wire);
  _check(decoded is BoundaryOk<Product>, 'a well-formed payload decodes');

  final bad = Product.descriptor.fromWire(<String, Object?>{
    'id': 'p3',
    'name': 'Chair',
    'price': 'free',
  });
  _check(
    bad is BoundaryErr<Product>,
    'a mistyped payload is a typed boundary error',
  );

  final deleted = store.delete(Product.descriptor, 'p1');
  _check(deleted, 'delete reports the removal');
  _check(store.read(Product.descriptor, 'p1') == null, 'the entity is gone');
}

Future<void> _pipeline() async {
  print('== Pipeline ==');

  final trace = <String>[];
  final pipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
      RecordingMiddleware(trace),
      // The shipped retry layer: it re-runs the inner chain on a retryable
      // failure and gives up after `maxAttempts`.
      RetryMiddleware<LoadPriceIntent, double>(),
    ],
  );

  final result = await pipeline.run(
    const LoadPriceIntent('SKU-1'),
    ZfaContext.root(),
    handler: loadPrice,
  );

  final price = result.fold(
    (value) => value,
    (failure) => throw StateError('unexpected failure: ${failure.message}'),
  );
  print('result: $price');
  _check(price == 12.5, 'the pipeline ran the handler through its layers');
  _check(trace.single == 'recording', 'the middleware intercepted once');

  // A failure from the handler comes back as an Err, not a throw.
  final failed = await pipeline.run(
    const LoadPriceIntent('MISSING'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(failed is Err<double, AppFailure>, 'a handler failure is an Err');
}

void _proof() {
  print('== Proof ==');

  final clock = ZfaVirtualClock(1);
  clock.advance(const Duration(minutes: 5));
  print('clock advanced: ${clock.elapsed}');

  final expired = ZfaContext.root(
    deadline: DateTime.now().subtract(const Duration(seconds: 1)),
  );
  print('expired: ${expired.isExpired()}');
  _check(expired.isExpired(), 'a past deadline reads as expired');
  _check(!ZfaContext.root().isExpired(), 'a root context has no deadline');
}

void _check(bool condition, String what) {
  if (!condition) {
    throw StateError('example check failed: $what');
  }
}
