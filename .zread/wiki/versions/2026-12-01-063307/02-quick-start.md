This page takes you from zero to a verified local run of `zuraffa_core`. It focuses on the smallest successful path: install the package, run the bundled example, and understand the first APIs you will call. The kernel is intentionally a pure-Dart runtime layer with a tightly controlled public export list, so the Quick Start is deliberately narrow and executable rather than broad.

Sources: [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L35), [pubspec.yaml](../../../../pubspec.yaml#L1-L20)

## 1. Prerequisites and Install

Use Dart `^3.8.0` or newer. The package is currently on a prerelease fleet line and is consumed locally by path or by Git until publication is available.

| Item | Requirement | Notes |
|---|---|---|
| Dart SDK | `^3.8.0` | Declared in package metadata |
| Runtime dependencies | `zorphy_annotation`, `meta`, `logging` | Intentionally minimal |
| Install source | Path or Git | Use the method that matches your local checkout |
| Public import | `package:zuraffa_core/zuraffa_core.dart` | Single public barrel file |

```yaml
dependencies:
  zuraffa_core:
    path: ../zuraffa_core
```

The public surface is an allowlist exported from one library file. That means your first integration should import only `package:zuraffa_core/zuraffa_core.dart`, not internal `src` paths.

Sources: [pubspec.yaml](../../../../pubspec.yaml#L1-L20), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L1-L35), [README.md](../../../../README.md#L76-L97)

## 2. Your First Kernel Program

Start with `Result<T, AppFailure>` because it is the kernel’s default return contract. `Result` is sealed with `Ok` and `Err`, so `switch` and `fold` are exhaustive and failures remain typed.

```dart
import 'package:zuraffa_core/zuraffa_core.dart';

Result<int, AppFailure> parseAge(Object? raw) => switch (raw) {
  final int age when age >= 0 => Result.ok(age),
  final Object? value => Result.err(
    AppFailure.boundaryViolation(
      message: 'age must be a non-negative int, got $value',
      violations: const <FieldViolation>[],
    ),
  ),
};

void main() {
  final message = parseAge(41).fold(
    (age) => 'age=$age',
    (failure) => 'failed: ${failure.message}',
  );
  print(message);
}
```

This tiny program teaches the first architectural rule: invalid input becomes an `AppFailure`, never a raw exception crossing your API boundary.

Sources: [result.dart](../../../../lib/src/failure/result.dart#L6-L42), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L17-L67), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L69-L120)

## 3. Run the Bundled Example Immediately

The fastest reliable verification path is the included example. It is self-contained and asserts expected behavior as it runs.

```mermaid
flowchart TD
    A[Open example directory] --> B[dart pub get]
    B --> C[dart run]
    C --> D{All assertions pass?}
    D -- Yes --> E[Print all example checks passed]
    D -- No --> F[Exit non-zero]
```

```bash
cd example
dart pub get
dart run
```

Expected terminal success marker:

```text
all example checks passed
```

The example depends on the kernel by path (`../`), so it always tests your current working copy.

Sources: [example/README.md](../../../../example/README.md#L1-L13), [README.md](../../../../README.md#L332-L375), [pubspec.yaml](../../../../example/pubspec.yaml#L1-L14)

## 4. Understand the First Five Surfaces

The example is a guided tour of the core building blocks. For a beginner, learn these five first and defer the rest until you need offline sync, links, or proof tooling.

| Surface | Purpose | Minimal usage |
|---|---|---|
| `Result` / `AppFailure` | Typed success/failure | Return `Result.ok` or `Result.err` |
| `ZfaContext` | Ambient execution scope | Create with `ZfaContext.root()` |
| `ZfaUseCase` | One unit of behavior | Implement `execute`, call `call` |
| Signals | Reactive values | Create `ZfaSignal`, `ZfaComputed`, `ZfaEffect` |
| `ZfaStore` | Normalized reactive entities | Register descriptor, then `upsert/read/query` |

A first use case looks like this:

```dart
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async {
    return switch (intent.sku) {
      'SKU-1' => 12.5,
      _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
    };
  }
}
```

`call` checks cancellation/deadline/budget before `execute` runs. This is why beginners should always invoke use cases through `call`, not `execute` directly.

Sources: [zfa_usecase.dart](../../../../lib/src/usecase/zfa_usecase.dart#L7-L35), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L31-L87), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L122-L181)

## 5. Add Signals and Store Safely

Signals are owner-keyed. In beginner terms, bind reactive nodes to an owner object so their lifetime is predictable and leak-free.

```dart
final owner = Object();
final cart = ZfaSignal<int>(owner, 2);
final total = ZfaComputed<double>(owner, () => cart.value * 12.5);
ZfaEffect(owner, () => print(total.value));
```

For entities, register a descriptor before using `ZfaStore`. The store is reflection-free and resolves all entity behavior through explicit descriptors.

```dart
final registry = ZfaTypeRegistry()..register(Product.descriptor);
final store = ZfaStore(registry: registry, owner: owner);
store.upsert(Product.descriptor, const Product(id: 'p1', name: 'Lamp', price: 40));
```

If you skip registration, later store operations cannot resolve the entity correctly.

Sources: [zfa_signals.dart](../../../../lib/src/signals/zfa_signals.dart#L1-L16), [zfa_type_registry.dart](../../../../lib/src/store/zfa_type_registry.dart#L5-L35), [zfa_store.dart](../../../../lib/src/store/zfa_store.dart#L8-L76)

## 6. Add a Middleware Pipeline

When your use case is ready for cross-cutting behavior (retry, telemetry, policy), wrap it in `ZfaPipeline`. Middleware order is deterministic: first in the list is outermost.

```mermaid
flowchart LR
    A[Middleware 1] --> B[Middleware 2]
    B --> C[Handler]
    C --> B
    B --> A
```

```dart
final pipeline = ZfaPipeline<LoadPriceIntent, double>(
  middlewares: [RetryMiddleware<LoadPriceIntent, double>()],
);

final result = await pipeline.run(
  const LoadPriceIntent('SKU-1'),
  ZfaContext.root(),
  handler: loadPrice,
);
```

A handler returns `Future<Result<O, AppFailure>>`; pipeline execution catches typed `AppFailure` throws and returns `Err`.

Sources: [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L7-L103), [zuraffa_core_example.dart](../../../../example/bin/zuraffa_core_example.dart#L246-L280)

## 7. Troubleshooting Quick Reference

| Symptom | Likely cause | Fix |
|---|---|---|
| `dart run` fails before example starts | Missing dependency fetch | Run `dart pub get` in `example/` |
| Import errors for internal files | Using `src` paths | Import only public barrel |
| Missing descriptor failure | Registry not seeded | Register descriptor before store use |
| Cancellation failure before body | Context already done | Use a fresh live `ZfaContext` |
| Middleware not intercepting | Wrong order or short-circuit layer | Review middleware list order |
| Example exits non-zero | Behavioral regression assertion | Treat as failing test and inspect output |

Sources: [example/README.md](../../../../example/README.md#L7-L24), [zfa_context.dart](../../../../lib/src/context/zfa_context.dart#L71-L87), [zfa_type_registry.dart](../../../../lib/src/store/zfa_type_registry.dart#L44-L58)

## Suggested Reading Progression

Use this order after Quick Start:

1. [Overview](01-overview.md)
2. [Quick Start](02-quick-start.md) (current page)
3. [Running the Executable Example](03-running-the-executable-example.md)
4. [Kernel Architecture and the Three-Layer Zuraffa v8 Stack](04-kernel-architecture-and-the-three-layer-zuraffa-v8-stack.md)
5. [Non-Negotiable Kernel Rules and Dependency Boundaries](05-non-negotiable-kernel-rules-and-dependency-boundaries.md)
6. [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md)
7. [Hierarchical ZfaContext and Cooperative Checkpoints](07-hierarchical-zfacontext-and-cooperative-checkpoints.md)
8. [Use Case Templates: Sync, Async, Stream, and Background](09-use-case-templates-sync-async-stream-and-background.md)