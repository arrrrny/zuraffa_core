This page documents **ZFC-020**, the descriptor vocabulary by which the Zuraffa v8 runtime kernel (Layer 1) hands a **Layer 2 self-host factory** everything it needs to emit a runnable host (Layer 3): which persistence backend, which capability services, which replica link, and how the DI bootstrap, testing contract and Flutter bridge are wired. It is the seam that lets a single hand-written kernel generate many concrete hosts without ever re-acquiring a tool-time dependency. The material here is the direct complement of the versioned plugin ABI, which is covered separately in [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi).

## The Self-Host Generation Model

Zuraffa v8 splits *generation* from *execution* into three layers, and this page lives at the boundary between the first two. Layer 1 is the only hand-written runtime; it owns the descriptor types the generator targets. Layer 2 (`zuraffa_codegen`) is a human-written generator that emits 100% `code_builder` output. Layer 3 is the generated apps, UI and plugins. The self-host vocabulary is the **data contract** a Layer 2 factory reads to decide the concrete shape of the Layer 3 host it emits — it is consumed at codegen time as immutable Dart values, and no descriptor serializes across a wire yet, so none carries a generated `ZorphyValue` codec. A codec is added only when a factory first serializes one.

```mermaid
flowchart LR
    subgraph L1["Layer 1 — zuraffa_core (hand-written)"]
        SPEC["ZfaLayerSpec\n+ sub-descriptors"]
        SVC["Capability Service\ninterfaces"]
        MIS["ZfaMisuseError"]
    end
    subgraph L2["Layer 2 — zuraffa_codegen (generator)"]
        FACT["Self-host factory\n#104 / #105 / #106 / #107 / #110"]
    end
    subgraph L3["Layer 3 — generated host"]
        HOST["Composition root\n+ providers + Flutter bridge"]
    end
    SPEC -->|read at codegen time| FACT
    SVC -->|codes against contract| FACT
    FACT -->|emits| HOST
    HOST -->|supplies concrete| SVC
    HOST -->|throws on misuse| MIS
```

The critical property of this model is **inversion of the dependency direction**: the factory *codes against* the service contracts, and the generated host *supplies* the concrete provider. Because the contracts are pure interfaces carrying no behavior, a provider is free to back them with whatever platform primitive fits — a monotonic clock, a UUID generator, a SHA-256 implementation, a locale table, or a session store.

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L1-L13), [zfa_services.dart](lib/src/service/zfa_services.dart#L1-L9), [README.md](README.md#L56-L74)

## The ZfaLayerSpec Aggregate

`ZfaLayerSpec` is the single descriptor a Layer 2 self-host factory reads to emit a host. It bundles the public export names with every sub-descriptor the factory needs, and its value equality compares the export list structurally so that two specs with the same exports and sub-descriptors are equal. The aggregate is a `final`, `@immutable` value object; the vocabulary is deliberately split into **variant sub-descriptors**, which are enums with value semantics and exhaustive `switch` support, and **structural sub-descriptors**, which are `@immutable` value objects with field-by-field value equality.

```mermaid
flowchart TD
    SPEC["ZfaLayerSpec\n(aggregate, @immutable)"]
    SPEC --> PE["publicExports : List<String>"]
    SPEC --> P["persistence : ZfaPersistenceDescriptor\n(enum)"]
    SPEC --> C["capabilities : ZfaCapabilityDescriptor\n(enum)"]
    SPEC --> L["links : ZfaLinkDescriptor\n(enum)"]
    SPEC --> DI["diContract : ZfaDiBootstrapDescriptor\n(value object)"]
    SPEC --> T["testingContract : ZfaTestingContract\n(value object)"]
    SPEC --> F["flutterBridge : ZfaWidgetBridgeDescriptor\n(value object)"]
```

The table below enumerates each field, its kind, and the decision it encodes for the factory.

| Field | Type | Kind | Decision it encodes |
| --- | --- | --- | --- |
| `publicExports` | `List<String>` | structural (list) | The export names the generated host re-exports |
| `persistence` | `ZfaPersistenceDescriptor` | variant (enum) | The persistence backend |
| `capabilities` | `ZfaCapabilityDescriptor` | variant (enum) | The capability service exposed |
| `links` | `ZfaLinkDescriptor` | variant (enum) | The replica link transport |
| `diContract` | `ZfaDiBootstrapDescriptor` | structural | Composition-root entrypoint + eager-singleton policy |
| `testingContract` | `ZfaTestingContract` | structural | Fake injection + deterministic clock policy |
| `flutterBridge` | `ZfaWidgetBridgeDescriptor` | structural | Mount-point widget + hot-reload policy |

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L204-L280), [zfa_layer_spec_test.dart](test/unit/layer/zfa_layer_spec_test.dart#L99-L124)

## Variant Descriptors: The Closed Choice Sets

The three variant sub-descriptors are plain enums. Their closed value sets are what make a factory's `switch` exhaustive: adding a backend, capability or transport is a compile-time event that forces every consuming `switch` to be revisited, never a silent runtime drift. The persistence enum names four backends, the capability enum names five services, and the link enum names three transports.

| Enum | Values | Meaning |
| --- | --- | --- |
| `ZfaPersistenceDescriptor` | `inMemory`, `hiveCe`, `sqlite`, `fileWal` | Ephemeral process-local, `hive_ce` boxed, SQLite, append-only file WAL |
| `ZfaCapabilityDescriptor` | `clock`, `randomId`, `cryptoHash`, `i18n`, `session` | The five capability services (see next section) |
| `ZfaLinkDescriptor` | `inProcess`, `isolate`, `socket` | Same-isolate loopback, isolate port pair, cross-process socket |

The enum value sets are pinned by exhaustive equality assertions in the unit suite, so a reordering or addition is a deliberate, visible edit rather than an accident.

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L55-L98), [zfa_layer_spec_test.dart](test/unit/layer/zfa_layer_spec_test.dart#L11-L42)

## Structural Descriptors: The Value Objects

The three structural sub-descriptors are `@immutable` value objects, each with a documented default that a factory may rely on. `ZfaDiBootstrapDescriptor` names the composition-root `entrypoint` and defaults `eagerSingletons` to `true` (build singletons up front rather than on first resolve). `ZfaTestingContract` defaults both `injectFakes` and `deterministicClock` to `true`, so a generated host is testable and reproducible unless a spec explicitly opts out. `ZfaWidgetBridgeDescriptor` names the `mountPoint` widget and defaults `hotReload` to `true` for development builds.

The value semantics are not cosmetic — they are load-bearing for the release gates. Each type implements `==` and `hashCode` over its fields, and the tests deliberately construct **non-const** instances so the `identical` short-circuit is bypassed and the field comparison actually runs. The hash argument order is pinned by comparing against a hand-built `Object.hash(...)` with a field-differing instance, so a swapped-argument hash (a classic mutation) fails the suite rather than surviving.

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L100-L202), [zfa_layer_spec_test.dart](test/unit/layer/zfa_layer_spec_test.dart#L44-L97)

## Capability Services: The Service → Provider Seam

The `ZfaCapabilityDescriptor` enum is only half of the capability story; the other half is the set of **pure interfaces** in the service vocabulary. A factory codes against these interfaces, and the generated host supplies a concrete provider. Because the interfaces carry no behavior, the same contract can be satisfied by a real platform primitive in production and a virtual/fake in tests and replays — which is exactly what the `ZfaTestingContract.deterministicClock` flag drives.

```mermaid
flowchart LR
    CD["ZfaCapabilityDescriptor.clock"] --> CS["ClockService"]
    CD2[".randomId"] --> RS["RandomIdService"]
    CD3[".cryptoHash"] --> HS["CryptoHashService"]
    CD4[".i18n"] --> IS["I18nService"]
    CD5[".session"] --> SS["SessionService"]
    CS -->|"prod: monotonic clock"| P1["Platform provider"]
    CS -->|"test: virtual clock"| P2["Fake provider"]
```

| Descriptor | Service interface | Contract surface | Representative provider |
| --- | --- | --- | --- |
| `clock` | `ClockService` | `now()`, `sleep(duration)` | Monotonic clock; virtual clock in tests |
| `randomId` | `RandomIdService` | `nextId()` | UUID generator |
| `cryptoHash` | `CryptoHashService` | `sha256(bytes)` → lowercase hex | SHA-256 implementation |
| `i18n` | `I18nService` | `activeLocale`, `t(key, [params])` | Locale table |
| `session` | `SessionService` | `read(key)`, `write(key, value)`, `clear()` | Key/value session store |

Two design nuances are worth an advanced reader's attention. First, `ClockService.sleep` is documented to complete only when the pause elapses, and a virtual-clock provider advances only when told to — this is what keeps time-dependent flows deterministic under replay. Second, `SessionService` exposes a **synchronous** snapshot surface (`read` observes the most recently `write`n value) while a provider is free to persist to an async backend behind that synchronous facade; the contract fixes the *shape*, not the *implementation*.

Sources: [zfa_services.dart](lib/src/service/zfa_services.dart#L11-L60), [zfa_services_test.dart](lib/src/service/zfa_services.dart#L1-L9), [zfa_services_test.dart](test/unit/service/zfa_services_test.dart#L11-L114)

## ZfaMisuseError: The Typed Diagnostic at the Host Boundary

A generated composition root must signal contract misuse — resolving a service before bootstrap, registering a duplicate type, driving a torn-down host — without rethrowing a raw exception across the wire (AGENTS.md rule 4). `ZfaMisuseError` is the typed vehicle for that: a `final`, `@immutable` value object that `implements Exception` so an emitted host can `throw` it without tripping the `only_throw_errors` lint, and whose value equality over `message` and `fixHint` makes two identical misuses compare equal in a test.

The `fixHint` field is the deliberate differentiator from a bare exception: it carries the actionable remediation a developer reads to correct the call, kept beside `message` so the diagnostic is self-explaining at the throw site. The `hashCode` pins the field order `Object.hash(message, fixHint)`, verified by a test that would fail on a swapped-argument mutation.

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L17-L53), [zfa_layer_spec_test.dart](test/unit/layer/zfa_layer_spec_test.dart#L220-L260)

## Why No Wire Codec — and When That Changes

Every other descriptor family in the kernel eventually grows a `ZorphyValue` codec because it crosses a trust boundary. The self-host vocabulary deliberately does **not**: these descriptors are consumed at codegen time as immutable Dart values and never serialized across a wire. The file header states the rule explicitly — a codec is added when a factory first serializes one — which keeps the surface minimal and avoids enshrining a wire format before any producer needs it. This is the same discipline that governs the plugin ABI, where the wire form is pinned to a single `pluginApiVersion` and an incompatible plugin is refused at the boundary rather than loaded; that contract is documented in [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi).

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L9-L12), [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L1-L19)

## How the Vocabulary Is Pinned by the Release Gates

The self-host vocabulary is not merely documented — it is mechanically defended by the same gates that guard the rest of the kernel. The public surface is an **allowlist** pinned by a release test that constructs a `ZfaLayerSpec`, asserts every enum's cardinality (four persistence, five capability, three link), resolves every service interface type literal, and confirms `ZfaMisuseError` is a throwable `Exception`. Because the runtime floor forbids tool-time packages such as `analyzer`, `code_builder`, `get_it` and `hive_ce`, the descriptor vocabulary stays pure data — the factory that consumes it lives in Layer 2, never here. Finally, every source file backing this page is enrolled in the mutation sweep, so a surviving mutant in the value-semantics or enum wiring fails the merge.

| Gate | What it pins for ZFC-020 | Reference |
| --- | --- | --- |
| Public surface allowlist | Spec construction, enum cardinalities, service literals, misuse throwability | [public_surface_test.dart](test/release/public_surface_test.dart#L295-L325) |
| Dependency floor | No tool-time package (analyzer, code_builder, hive_ce, get_it, …) reaches `lib/` | [dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L26-L52) |
| Mutation scope | The layer, service and plugin sources are in the 100%-kill sweep | [mutation-scope.xml](mutation-scope.xml#L32-L47) |
| Sealed-by-default / typed-failures | Value objects are `@immutable`; misuse is a typed `Exception` | [AGENTS.md](AGENTS.md#L8-L14) |

Sources: [public_surface_test.dart](test/release/public_surface_test.dart#L288-L325), [dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L26-L52), [mutation-scope.xml](mutation-scope.xml#L32-L47), [AGENTS.md](AGENTS.md#L8-L14)

## Where This Sits in the Catalog

This page closes the **Codegen Seams** arc. Read it alongside the plugin ABI in [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi), which pins the *external-plugin* wire protocol (`json-rpc` over `stdio`, `pluginApiVersion = 1`) that complements the *self-host* descriptor vocabulary documented here. The link transport selected by `ZfaLinkDescriptor` is itself a first-class contract — an `abstract interface class` open for cross-library implementation — detailed in [Full-Duplex Patch Streaming over Link Transports](27-full-duplex-patch-streaming-over-link-transports). To see how the emitted host's runtime is then proven, continue to [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, Differential Gate](28-proof-primitives-virtual-clock-leak-detector-fuzz-runner-differential-gate) and [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix). For the merge gates that keep all of this fail-closed, proceed to [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) and [Mutation Scope, Survivor Triage and Fleet Version Locking](33-mutation-scope-survivor-triage-and-fleet-version-locking).