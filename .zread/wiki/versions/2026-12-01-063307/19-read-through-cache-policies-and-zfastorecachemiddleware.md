Caching in Zuraffa is not a storage concern bolted onto the entity store — it is a **read-through middleware layer** that sits inside the typed middleware onion and transparently serves values from an in-memory map before the inner layers (and ultimately the store handler) ever run. This page documents the two artifacts that make up that layer: the `CachePolicy` closed set that names the four standard read-through strategies, and `ZfaStoreCacheMiddleware`, the stateful `ZfaMiddleware` that enforces the chosen policy on every pass while guarding the wire trust boundary. The scope here is the cache mechanism itself; the onion it plugs into is covered in [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md), and the store it fronts is described in [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md).

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L21-L42), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L9-L10)

## The Read-Through Contract

"Read-through" means the cache is the first thing a read consults: on a hit it returns immediately, and on a miss it *reads through* to the source, then writes the result back so the next read is served locally. `ZfaStoreCacheMiddleware` realizes this as a `ZfaMiddleware<I, O>` whose `intercept` decides — per policy — whether to short-circuit the onion (serve from cache) or call `next` (read through to the inner layers). Because it implements the same `intercept` interface as every other layer, the cache is composable and orderable like any middleware, and a layer that returns without calling `next` short-circuits the rest of the onion exactly as the onion contract specifies.

The diagram below shows the layer's position: a read enters the middleware, the policy switch decides between a local cache hit and a read-through to `next`, and only successful results are written back into the cache map.

```mermaid
flowchart TD
    A["intercept(input, context, next)"] --> B["key = digest(input)"]
    B --> C{"policy switch"}
    C -->|noCache| N["next(input, context)"]
    C -->|cacheFirst| D{"fresh hit?"}
    C -->|networkFirst| R["next() first"]
    C -->|staleWhileRevalidate| S{"cached within maxAge?"}
    D -->|yes| HIT["return cached Ok"]
    D -->|no| R2["next() then remember"]
    R -->|Ok| MEM["remember(key, result)"]
    R -->|Err| FB{"fresh cache?"}
    FB -->|yes| HIT
    FB -->|no| ERR["return the Err"]
    S -->|no| R2
    S -->|yes| RV["next() revalidate, remember, serve stale"]
    N --> OUT["Result"]
    R2 --> OUT
    MEM --> OUT
    HIT --> OUT
    RV --> OUT
    ERR --> OUT
```

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L92-L129), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L28-L46)

## The CachePolicy Closed Set

`CachePolicy` is a **sealed union** generated from a hand-written `$CachePolicy` source declaration via Zorphy. The union is `sealed`, so any `switch` over it is exhaustive with **zero default arms** — a new policy variant cannot be added without every consumer (including the middleware's `intercept`) revisiting its `switch` and failing to compile until it handles the new case. Variants are constructed through generated redirecting factories (`CachePolicy.noCache()`, `CachePolicy.cacheFirst(…)`, and so on), and each carries only the configuration it needs.

| Factory | Variant type | Config field | Read behavior | Write behavior |
| --- | --- | --- | --- | --- |
| `CachePolicy.noCache()` | `NoCachePolicy` | none | always `next` | never |
| `CachePolicy.cacheFirst({ttl})` | `CacheFirstPolicy` | `Duration? ttl` | serve fresh hit, else read through | cache `Ok` on miss |
| `CachePolicy.networkFirst({ttl})` | `NetworkFirstPolicy` | `Duration? ttl` | read through, fall back to fresh cache on error | cache `Ok` |
| `CachePolicy.staleWhileRevalidate({maxAge})` | `StaleWhileRevalidatePolicy` | `Duration maxAge` | serve cached within `maxAge`, revalidate | cache revalidated `Ok` |

A `null` `ttl` on `cacheFirst` or `networkFirst` means the entry **never expires**; `staleWhileRevalidate` instead takes a required `maxAge` that bounds how old a served-stale value may be. The exhaustive-switch property is not incidental — it is the mechanism (ZFC-009) that keeps the policy set closed and the middleware honest, and it is exercised directly by a test that names every variant with no default arm.

Sources: [cache_policy.dart](../../../../lib/src/cache/cache_policy.dart#L5-L42), [cache_policy.dart](../../../../lib/src/cache/cache_policy.dart#L44-L80), [cache_policy_test.dart](../../../../test/unit/cache/cache_policy_test.dart#L4-L31)

## Anatomy of ZfaStoreCacheMiddleware

The middleware is a `final class` parameterized over the intent type `I` and output type `O`, and it is `@immutable` even though it owns a mutable cache map — the map is mutated only on the synchronous path before a future settles, mirroring the discipline of `DedupeMiddleware`. Construction requires a `policy` and a `decode` function, and accepts an optional `mode`, `clock`, and `digest`. The `clock` and `digest` injection points exist purely so expiry and keying are deterministic under test; both default to production behavior (`DateTime.now` and `intentDigest`).

| Constructor parameter | Type | Default | Role |
| --- | --- | --- | --- |
| `policy` | `CachePolicy` | required | the strategy `intercept` applies |
| `decode` | `ZfaCacheDecoder<I>` | required | wire→intent decoder at ingress |
| `mode` | `ZorphyWireMode` | `ZorphyWireMode.tolerant` | strictness enforced at the trust boundary |
| `clock` | `DateTime Function()` | `DateTime.now` | "now" for TTL / maxAge checks |
| `digest` | `String Function(I)` | `intentDigest` | cache key derivation |

The class holds three pieces of state: the injected `_clock` and `_digest` functions, and the `_cache` map from digest string to a `_CacheEntry<O>` — a value paired with the instant it was stored. The `ZfaCacheDecoder<I>` typedef matches the shape of a generated union's `fromWire` (a named `mode` parameter), so `CachePolicy.fromWire` or any entity codec can be passed directly as `decode`.

```mermaid
classDiagram
    class ZfaMiddleware~I,O~ {
        <<interface>>
        +intercept(input, context, next) Future~Result~
    }
    class ZfaStoreCacheMiddleware~I,O~ {
        +CachePolicy policy
        +ZfaCacheDecoder~I~ decode
        +ZorphyWireMode mode
        -DateTime Function() _clock
        -String Function~I~ _digest
        -Map _cache
        +decodeIngress(raw) Result~I,AppFailure~
        +intercept(input, context, next) Future~Result~
        -_fresh(key, ttl) Result?
        -_remember(key, result) void
        -_within(storedAt, window) bool
    }
    class CacheEntry~O~ {
        +O value
        +DateTime storedAt
    }
    ZfaMiddleware~I,O~ <|.. ZfaStoreCacheMiddleware~I,O~
    ZfaStoreCacheMiddleware~I,O~ --> CacheEntry~O~ : caches
    ZfaStoreCacheMiddleware~I,O~ --> CachePolicy : applies
```

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L15-L19), [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L43-L70), [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L153-L160)

## Policy Execution Semantics

The heart of the layer is `intercept`, whose `switch (policy)` has no default arm — the same exhaustiveness that seals the union also forces the middleware to handle every strategy explicitly. Each arm encodes a distinct read-through discipline. `noCache` simply delegates to `next`, never touching the map. `cacheFirst` checks for a fresh hit first and returns it, otherwise reads through and remembers the result. `networkFirst` inverts the order: it always reads through first, caches and returns an `Ok`, and only on an `Err` falls back to a fresh cached value (returning the original error when no fresh cache exists). `staleWhileRevalidate` serves a cached value that is within `maxAge` while *also* running `next` to revalidate and overwrite the entry for the next read; when nothing is cached or the entry is beyond `maxAge`, it reads through and remembers.

| Policy | Order of operations | On source `Ok` | On source `Err` |
| --- | --- | --- | --- |
| `noCache` | `next` only | return result | return result |
| `cacheFirst` | cache → source | (miss path) remember + return | return error (not cached) |
| `networkFirst` | source → cache | remember + return | fresh hit ?? error |
| `staleWhileRevalidate` | cache → source (revalidate) | serve stale, remember fresh | serve stale, remember (no-op) |

The `networkFirst` fallback and the `staleWhileRevalidate` revalidation are the two behaviors most easily confused, so the tests pin them separately: `networkFirst` returns the error when the cache is stale or absent, while `staleWhileRevalidate` reloads (rather than serving stale) once an entry is beyond `maxAge`.

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L92-L129), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L272-L332), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L411-L444)

## Freshness, TTL, and the Deterministic Clock

Freshness is computed by `_fresh`, which returns `null` on a miss or when a non-null `ttl` has elapsed, and an `Ok` wrapping the stored value otherwise. The elapsed check is delegated to `_within`, which computes `_clock().difference(storedAt)` and treats an entry as within the window when `age <= window` — the comparison is inclusive, so an entry **exactly at its TTL is still fresh**. This boundary condition is deliberately tested: advancing the clock by exactly the TTL still yields a cache hit and does not re-run the handler. Because "now" comes from the injected `_clock`, all expiry is deterministic under test rather than dependent on wall-clock time.

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L131-L150), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L141-L177)

## Only Successful Results Are Cached

The `_remember` helper folds the result and writes to the map **only on the `Ok` branch**; an `Err` is silently ignored, so a failed load is never stored and a later call retries the source. This is a correctness property, not an optimization: caching a failure would pin a transient error into the cache until its TTL expired. The behavior is verified by a test in which a failing handler is invoked twice and the call count reaches two, proving the failure was never cached.

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L139-L144), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L179-L215)

## Cache Keying with intentDigest

Entries are keyed by `_digest(input)`, which defaults to `intentDigest` — the same value-based digest the dedupe layer uses. `intentDigest` combines the intent's `toString` with its `hashCode`, so a value type with value-based `toString` and `hashCode` collapses value-equal intents onto one entry, while a type that overrides neither keys each instance by identity and is therefore never *wrongly* coalesced. That asymmetry is the safe direction: a missed share merely runs the handler twice, whereas a wrong share would serve one intent's cached value to a semantically distinct intent. Because the key derivation is injectable, a caller with a bespoke keying scheme can override `digest` without touching the middleware.

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L54-L56), [zfa_middlewares.dart](../../../../lib/src/pipeline/zfa_middlewares.dart#L8-L20)

## Wire-Mode Ingress at the Trust Boundary

Separate from the read-through path, the middleware enforces a `ZorphyWireMode` at ingress through `decodeIngress`, which runs the injected `decode` function under the configured `mode` and translates the outcome into the kernel's typed `Result`. A successful decode becomes an `Ok` carrying the intent; a boundary failure becomes an `Err` carrying an `AppFailure.boundaryViolation` whose `violations` describe every field that did not match. Under `ZorphyWireMode.strict`, an unknown key is rejected and surfaced as a `BoundaryViolationFailure` rather than silently dropped; under `ZorphyWireMode.tolerant` (the default), the additive unknown key is ignored and the decode succeeds. This keeps the "typed failures only" contract intact at the wire edge — a raw exception never crosses the boundary.

```mermaid
flowchart LR
    RAW["raw wire map"] --> DEC["decode(raw, mode)"]
    DEC -->|BoundaryOk| OK["Result.ok(intent)"]
    DEC -->|BoundaryErr| BV["AppFailure.boundaryViolation(violations)"]
    BV --> ERR["Result.err(BoundaryViolationFailure)"]
    MODE{"mode"} -.strict.-> DEC
    MODE -.tolerant.-> DEC
```

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L10-L19), [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L72-L90), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L189-L207), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L37-L71)

## Statefulness and Shared Caches

The layer is stateful — it owns the `_cache` map — yet it is declared `@immutable` because it mutates that map only synchronously, before any future settles, exactly as `DedupeMiddleware` does. The practical consequence is that two pipelines built from the same middleware instance share one cache, which is the intended composition model: build the layer once, thread it into multiple pipelines, and reads coalesce across them. The onion itself remains deterministic and rewirable only at construction, since `ZfaPipeline` freezes its middleware list into an unmodifiable copy.

Sources: [zfa_store_cache_middleware.dart](../../../../lib/src/cache/zfa_store_cache_middleware.dart#L38-L41), [zfa_middleware.dart](../../../../lib/src/pipeline/zfa_middleware.dart#L65-L102)

## Testing the Layer

The cache tests are built around two fixtures that make the layer fully deterministic: a mutable `_Clock` whose `advance` moves "now" forward so TTL and `maxAge` expiry is exact, and an `_okDecoder` that always succeeds so the read-through tests never exercise ingress. Each policy has a dedicated test asserting its call count and served value — `noCache` runs the handler every time, `cacheFirst` serves a fresh hit and reloads after TTL, `networkFirst` falls back only on a fresh cache, and `staleWhileRevalidate` serves stale then serves the refreshed value on the following read. The companion `cache_policy_test.dart` pins the closed-set contract (an exhaustive switch with no default arm), the wire round-trip, and value equality across variants, and constructs each hand-written `$`-prefixed source leaf so the 100% coverage gate sees them exercised.

Sources: [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L19-L34), [zfa_store_cache_middleware_test.dart](../../../../test/unit/cache/zfa_store_cache_middleware_test.dart#L73-L139), [cache_policy_test.dart](../../../../test/unit/cache/cache_policy_test.dart#L46-L92)

## Next Steps

The cache layer is one of the built-in middlewares that compose inside the onion; to see the others and how they order around the handler, continue to [Built-in Middlewares: Policy, Retry, Telemetry, and Dedupe](18-built-in-middlewares-policy-retry-telemetry-and-dedupe.md). For the onion mechanics that make short-circuiting and read-through possible, read [Typed Middleware Onion: ZfaPipeline and ZfaMiddleware](17-typed-middleware-onion-zfapipeline-and-zfamiddleware.md). To understand the typed `Result` and `AppFailure` that the layer only ever caches on the `Ok` branch, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md), and for how the closed-set exhaustiveness and coverage are enforced at merge time, see [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md).