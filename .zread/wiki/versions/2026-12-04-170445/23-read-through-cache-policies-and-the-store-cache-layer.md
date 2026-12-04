ZFC-009 adds one stateful layer to the middleware onion and one closed policy union to the public surface: `ZfaStoreCacheMiddleware<I, O>` and `CachePolicy`. Together they give a `ZfaPipeline` **read-through** semantics — a read that misses the cache falls through to the inner layers and the terminal handler, and a successful result is remembered under a value-based key. This page documents the four policy variants and their exact freshness arithmetic, the keying discipline the layer shares with dedupe, the wire-mode trust boundary exposed through `decodeIngress`, and the coherence limits that follow from the cache being a pipeline layer rather than a store-integrated structure. It assumes the onion model from [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition) and the digest discussion in [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe).

Sources: [cache_policy.dart](lib/src/cache/cache_policy.dart#L1-L42), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L21-L41), [zuraffa_core.dart](lib/zuraffa_core.dart#L9-L10)

## Where the Layer Sits

`ZfaPipeline.run` folds the frozen middleware list in declaration order with the first entry outermost, so the cache layer's position in the list decides whether it wraps or is wrapped by policy, retry, telemetry and dedupe. The diagram below reads as a single pass with `ZfaStoreCacheMiddleware` in the middle of the onion: work before `next` is the freshness probe, work after `next` is the `_remember` write, and a fresh hit returns without ever entering the inner layers.

```mermaid
flowchart LR
    IN["intent + ZfaContext"] --> P["PolicyMiddleware<br/>may short-circuit"]
    P --> R["RetryMiddleware<br/>re-drives next"]
    R --> C["ZfaStoreCacheMiddleware<br/>digest → probe → remember"]
    C -->|"fresh hit"| OUT["Ok(cached value)"]
    C -->|"miss / stale / noCache"| D["inner layers …"]
    D --> H["ZfaHandler<br/>terminal step"]
    H --> C
    C --> OUT
```

Two consequences follow from that placement and are worth holding onto while reading the rest of the page. First, a `RetryMiddleware` placed **inside** the cache layer is invisible to the cache: the layer sees one `next` call and one result, no matter how many attempts the retry layer made. Second, a `PolicyMiddleware` placed **outside** the cache denies before the cache is ever probed, so a denial is never served from a cached `Ok` — the ordering, not the cache, decides which failures can be masked.

Sources: [zfa_middleware.dart](lib/src/pipeline/zfa_middleware.dart#L48-L102), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L92-L129)

## The Two Halves of ZFC-009

The contract is split across a hand-written source file and its generated sibling, which is the standard shape for unions in this kernel. `cache_policy.dart` declares an abstract `$CachePolicy` annotated `@ZorphyUnion()` with four `$`-prefixed value leaves; the generator emits `cache_policy.zorphy.dart`, which is a `part of` the same library and provides the actual public `sealed class CachePolicy`, the redirecting `const` factories, the wire codec, and JSON-Pointer lenses. Application code constructs policies through `CachePolicy.noCache()`, `CachePolicy.cacheFirst(ttl: …)` and friends; the `$` leaves exist so the generator has a source of truth and so the coverage gate can pin their constructors.

| Artifact | Role | Public? |
|---|---|---|
| `$CachePolicy` + `$NoCachePolicy`, `$CacheFirstPolicy`, `$NetworkFirstPolicy`, `$StaleWhileRevalidatePolicy` | Hand-written source leaves the generator reads | No — `$`-prefixed, exercised only to pin constructors |
| `sealed class CachePolicy` + four leaf classes | The public union, redirecting factories, `==`/`hashCode`/`toString` | Yes |
| `CachePolicy.fromWire` / `toWire` / `fromJson` / `toJson` | Tagged codec keyed on `kind` | Yes |
| `CachePolicy.resolvePath` | JSON Pointer → `ZorphyLens` over `/ttl` and `/maxAge` | Yes |
| `ZfaStoreCacheMiddleware<I, O>` | The read-through layer | Yes |

Sources: [cache_policy.dart](lib/src/cache/cache_policy.dart#L19-L80), [cache_policy.zorphy.dart](lib/src/cache/cache_policy.zorphy.dart#L1-L150), [cache_policy_test.dart](test/unit/cache/cache_policy_test.dart#L46-L63)

Sealedness is the load-bearing property. Because `CachePolicy` is `sealed` and `intercept` switches over it with **zero default arms**, adding a fifth variant is a compile error in the middleware rather than a silent fall-through — the same exhaustiveness discipline the test suite asserts from the consumer side by naming every variant in a helper switch that has no default.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L98-L128), [cache_policy_test.dart](test/unit/cache/cache_policy_test.dart#L4-L31)

## The Four Policies and Their Exact Semantics

All four variants are value types; `ttl` is nullable and `null` means the entry never expires, while `staleWhileRevalidate` takes a required `maxAge` and no `ttl` at all. The table states precisely what each case does on a hit, a miss, and a failed load.

| Policy | Probe order | Fresh hit | Miss | Load returns `Ok` | Load returns `Err` |
|---|---|---|---|---|---|
| `NoCachePolicy()` | — | — | `next` | returned, **not** stored | returned |
| `CacheFirstPolicy({ttl})` | cache first | `Ok(cached)` returned, `next` skipped | `next`, then `_remember` | stored, returned | returned, **not** stored |
| `NetworkFirstPolicy({ttl})` | source first | — (only used as fallback) | `next`, then `_remember` | stored, returned | fresh cache hit if any, else the `Err` |
| `StaleWhileRevalidatePolicy({maxAge})` | cache first, age ≤ `maxAge` | `Ok(cached)` returned **after** revalidation | `next`, then `_remember` | stored; stale value still returned this pass | stale value still returned; nothing stored |

Sources: [cache_policy.dart](lib/src/cache/cache_policy.dart#L22-L41), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L100-L128)

Freshness is a single comparison, and its boundary is inclusive. `_within` computes `_clock().difference(storedAt)` and accepts the entry when `age <= window`, so an entry **exactly at** its TTL is still served; expiry begins one microsecond later. A `null` `ttl` short-circuits the check entirely in `_fresh`, which is what makes the "never expires" reading of `cacheFirst()` and `networkFirst()` true rather than merely documented. Every hit is materialised as a fresh `Ok<O, AppFailure>(entry.value)`, so callers receive a value-equal but distinct `Result` wrapper on each hit.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L131-L150), [zfa_store_cache_middleware_test.dart](test/unit/cache/zfa_store_cache_middleware_test.dart#L141-L177)

Only successes are stored. `_remember` folds the result and writes `_cache[key]` exclusively in the `Ok` arm, so a failed load leaves no negative entry and the next call retries the source — asserted directly by a test that runs a failing handler twice and observes `calls == 2` with the identical failure instance both times.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L139-L144), [zfa_store_cache_middleware_test.dart](test/unit/cache/zfa_store_cache_middleware_test.dart#L179-L215)

### `staleWhileRevalidate` Is Not a Background Refresh

This is the one place where the informal reading of the policy name diverges from the implementation, and it matters for latency budgets. The stale branch does `final revalidated = await next(input, context);` **before** returning `Ok(cached.value)`. The caller therefore pays the full inner-pipeline latency of the revalidation on the very pass that receives the stale value; what it gains is the *value* of the previous generation rather than the new one. The revalidation's `storedAt` becomes the new baseline, so `maxAge` is measured from the last revalidation, not from the first store. If the revalidation fails, the `Err` is dropped on the floor by `_remember` and the stale `Ok` is still returned — the failure is not surfaced to this caller.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L117-L127)

The test suite pins both readings. One test observes the sequence `v1`, then stale `v1` with `calls == 2`, then `v2` on the following read; another advances the clock past `maxAge` and asserts the value is reloaded (`v2`) rather than served stale.

Sources: [zfa_store_cache_middleware_test.dart](test/unit/cache/zfa_store_cache_middleware_test.dart#L334-L382), [zfa_store_cache_middleware_test.dart](test/unit/cache/zfa_store_cache_middleware_test.dart#L411-L444)

## Keying: One Digest, Two Trust Levels

The cache key is `_digest(input)`, defaulting to the same top-level `intentDigest` the dedupe layer uses: `'${intent.toString()}@${intent.hashCode}'`. That default is the *safe* direction — a type that overrides neither `toString` nor `hashCode` keys each instance by identity and so is never wrongly shared, at the cost of missing shareable entries. Generated `@ZorphyIntent` types emit a field-based `intentDigest()` that is the stronger key, and the layer accepts it by injection; the self-checking example does exactly that and notes the kernel default is identity-based.

```dart
// Default: identity-safe, may miss shareable entries.
ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
  policy: CachePolicy.cacheFirst(ttl: const Duration(minutes: 1)),
  decode: decode,
  clock: () => clock.now,
)

// Field-based: value-equal intents share one entry.
ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
  policy: CachePolicy.cacheFirst(ttl: const Duration(minutes: 1)),
  decode: decode,
  clock: () => clock.now,
  digest: (intent) => intent.intentDigest(),
)
```

Sources: [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L8-L20), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L754-L774)

The layer is stateful but deliberately not instance-exclusive. `_cache` is a plain `Map<String, _CacheEntry<O>>` mutated only on the synchronous path before a future settles — the same discipline `DedupeMiddleware` documents for its in-flight map — so two pipelines constructed from the *same* middleware instance share one cache, while two instances never do. Two structural consequences deserve explicit statement because the class does not advertise them: there is **no capacity bound and no eviction policy** (entries leave only by being overwritten or by expiring logically — a stale entry is never removed, merely ignored), and there is **no invalidation hook**, so nothing outside this layer can drop an entry.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L38-L41), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L67-L70), [zfa_middlewares.dart](lib/src/pipeline/zfa_middlewares.dart#L142-L161)

## Coherence With the Store

The name `ZfaStoreCacheMiddleware` describes its intended host, not a dependency: the class is generic over `<I, O>` and never reads a `ZfaStore`, a descriptor, or the store's revision signal. The store exposes `revision` precisely so a host can key derived caches off it, but wiring that coherence is the caller's job — the layer offers TTL and `maxAge` as the only automatic expiry, plus overwrite-on-successful-load through the same instance.

| Concern | Owned by the cache layer | Owned by the caller |
|---|---|---|
| Key derivation | Yes — `_digest`, injectable | Choosing identity vs field-based digest |
| Freshness window | Yes — `ttl` / `maxAge` via injected clock | Choosing the duration |
| Liveness on failure | Yes — `Err` never cached | Retry placement in the onion |
| Invalidation on external mutation | No | Keying off `ZfaStore.revision` or constructing a new layer |
| Capacity / eviction | No | Bounding key cardinality upstream |

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L43-L70), [zfa_store.dart](lib/src/store/zfa_store.dart#L57-L62)

For deterministic expiry the constructor takes `DateTime Function()? clock`, defaulting to `DateTime.now`. Tests inject a mutable `_Clock` and advance it explicitly; the example injects `ZfaVirtualClock`, whose epoch is derived from a seed by pure integer arithmetic and whose `advance` clamps non-positive deltas so simulated time can never run backward. The cache's own arithmetic — one `difference` and one `<=` — is therefore fully reproducible under a proof harness.

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L47-L56), [zfa_virtual_clock.dart](lib/src/proof/zfa_virtual_clock.dart#L16-L55), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L751-L764)

## The Wire-Mode Trust Boundary

Alongside the read-through path, the layer carries an explicit ingress decoder, and the two are independent: `intercept` never calls `decodeIngress`. Ingress decoding is opt-in at the transport edge, which is why the typedef is shaped to accept a generated codec directly — a generated union's `fromWire` has exactly the signature `(Map<String, Object?> raw, ZorphyWireMode mode)`, so `CachePolicy.fromWire` can be handed over as `decode` with no adapter.

```dart
typedef ZfaCacheDecoder<I> =
    ZorphyBoundaryResult<I> Function(
      Map<String, Object?> raw,
      ZorphyWireMode mode,
    );
```

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L10-L19), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L72-L90)

`decodeIngress` converts the boundary result into the pipeline's own union: an `Ok(I)` on success, and on failure an `Err` carrying `AppFailure.boundaryViolation` whose `violations` are the decoder's `FieldViolation` list verbatim, with a message naming the target type. Nothing is re-thrown, which is what keeps a raw exception from crossing the wire boundary.

| Mode | Unknown key in `raw` | Result of `decodeIngress` |
|---|---|---|
| `ZorphyWireMode.strict` (opt-in) | Rejected — one `unknown_field` violation per undeclared key | `Err(BoundaryViolationFailure)` with non-empty `violations` |
| `ZorphyWireMode.tolerant` (default) | Ignored as additive | `Ok(I)` |

Sources: [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L29-L32), [zfa_store_cache_middleware.dart](lib/src/cache/zfa_store_cache_middleware.dart#L79-L90), [cache_policy.zorphy.dart](lib/src/cache/cache_policy.zorphy.dart#L214-L228)

Both modes are pinned by a test pair that builds the same wire map — a valid `noCache` payload plus a `'surprise'` key — and asserts a `BoundaryViolationFailure` under `strict` and an `Ok` under `tolerant`. The generated dispatch underneath is a `kind`-tag switch over the four snake-case discriminators (`no_cache_policy`, `cache_first_policy`, `network_first_policy`, `stale_while_revalidate_policy`), with a single `/kind` violation listing the admissible tags when the discriminator is missing, non-string, or unknown.

Sources: [zfa_store_cache_middleware_test.dart](test/unit/cache/zfa_store_cache_middleware_test.dart#L37-L71), [cache_policy.zorphy.dart](lib/src/cache/cache_policy.zorphy.dart#L28-L102)

## What Is Guaranteed, and by What

All three cache files are inside the mutation scope, so the behaviors above are mutation-tested rather than merely line-covered. The wire matrix test exists because the generated codec had full line coverage with 77 of 136 mutants surviving: it now asserts the JSON-Pointer literals, the depth-guard text, the strict-mode rejection, and each leaf's parameter defaults by entering the leaves directly — the union root forwards `mode`/`depth`/`maxDepth` explicitly, so a flipped leaf default is invisible unless the leaf is called on its own. The single documented exclusion is the union root's `toWire`, which is unreachable because the union is sealed and every leaf overrides it, proven empirically by inserting a throwing statement that left the suite green.

Sources: [mutation-scope.xml](mutation-scope.xml#L22-L24), [mutation-scope.xml](mutation-scope.xml#L118-L136), [cache_policy_wire_matrix_test.dart](test/unit/cache/cache_policy_wire_matrix_test.dart#L1-L80)

The release gate checks the surface from the outside: it constructs `CachePolicy.cacheFirst(...)`, asserts `ZfaStoreCacheMiddleware` satisfies `ZfaMiddleware<I, O>`, and round-trips `decodeIngress(CachePolicy.noCache().toWire())` into an `Ok`. The example runs all four variants in one loop and asserts the per-policy call counts — `noCache` 2, `cacheFirst` 1, `networkFirst` 2, `staleWhileRevalidate` 2 — which is the fastest executable summary of the policy table.

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L115-L127), [zuraffa_core_example.dart](example/bin/zuraffa_core_example.dart#L775-L785)

## Where to Go Next

The layer that shares this file's keying discipline and contrasts with it by holding no result state is documented in [Built-In Layers: Policy, Retry, Telemetry and Dedupe](22-built-in-layers-policy-retry-telemetry-and-dedupe); the composition rules that fix where the cache sits relative to retry and policy are in [The Typed Middleware Onion and Deterministic Composition](21-the-typed-middleware-onion-and-deterministic-composition). For the failure type `decodeIngress` produces, see [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy), and for the store whose `revision` a host can key coherence off, see [Normalization, Reactive Revisions, Immutable Queries and Documents](16-normalization-reactive-revisions-immutable-queries-and-documents). The deterministic clock used to make expiry reproducible is introduced in [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate), and the mutation-scope mechanics behind the guarantee ledger are in [Mutation Scope, Survivor Triage and Fleet Version Locking](33-mutation-scope-survivor-triage-and-fleet-version-locking).