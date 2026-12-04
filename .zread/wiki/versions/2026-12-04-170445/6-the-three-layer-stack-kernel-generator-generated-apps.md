Zuraffa v8 is built on a deliberate separation between the code humans write and the code a machine emits. Understanding that separation is the prerequisite for everything else in this wiki: it explains why the kernel is tiny, why it is sealed, why it has no Flutter dependency, and why generated applications can be *proved* rather than merely tested. This page maps the three layers, names the seams that connect them, and shows where each layer physically lives — the hand-written kernel in this repository, the generator and the generated fleet in sibling packages.

Sources: [README.md](README.md#L5-L10), [AGENTS.md](AGENTS.md#L1-L6)

## The Three Layers at a Glance

The architecture splits **generation from execution**. Only the bottom layer is hand-written; everything above it is emitted by the generator *from the kernel's own descriptor types*. The consequence is a strict rule: if a change needs runtime behaviour, it lives in the kernel or it does not exist.

```mermaid
graph TD
    subgraph L1["Layer 1 — zuraffa_core (hand-written, this repo)"]
        K["Runtime kernel<br/>Result · UseCase · Signals · Store · Pipeline · WAL"]
    end
    subgraph L2["Layer 2 — zuraffa_codegen (hand-written generator)"]
        G["Emits 100% code_builder output<br/>targets kernel descriptor types"]
    end
    subgraph L3["Layer 3 — generated fleet (machine-written)"]
        A["zuraffa · zuraffa_flutter · zuraffa_* plugins"]
    end
    G -->|reads descriptors from| K
    G -->|emits| A
    A -->|depends on| K
```

The three layers divide cleanly by **who writes the code** and **what runs where**. Layer 1 is the only runtime the framework ships by hand; Layer 2 is a build-time tool that never ships to a device; Layer 3 is the code that actually runs in production, produced entirely by Layer 2.

| Layer | Package | Written by | Runs at | Depends on |
| --- | --- | --- | --- | --- |
| 1 — runtime kernel | **`zuraffa_core`** | humans (this repo) | build + runtime | `zorphy_annotation`, `meta`, `logging` only |
| 2 — generator | `zuraffa_codegen` | humans; emits 100% `code_builder` output | build time only | Layer 1 descriptor types |
| 3 — generated apps, UI, plugins | `zuraffa`, `zuraffa_flutter`, `zuraffa_*` | the generator | runtime (server, CLI, Flutter) | Layer 1 at runtime |

Sources: [README.md](README.md#L56-L74), [pubspec.yaml](pubspec.yaml#L8-L11)

## Layer 1 — The Hand-Written Runtime Kernel

Layer 1 is `zuraffa_core`, and it is deliberately tiny and dependency-free. It owns exactly the types the generator *targets*: the sealed `Result`/`AppFailure` union, the use-case base classes, the owner-keyed reactive graph, the normalized entity store with its reflection-free `ZorphyEntityDescriptor` seam, the typed middleware onion, and the WAL/outbox durability primitives. The entire public surface is a single allowlisted file, `lib/zuraffa_core.dart`, which re-exports each of these subsystems and nothing more.

Sources: [README.md](README.md#L66-L74), [zuraffa_core.dart](lib/zuraffa_core.dart#L1-L39)

The reason the kernel is sealed, typed, and free of any Flutter dependency is architectural, not stylistic. Because everything above it is generated, the kernel must run anywhere the generated layer runs — including AOT-compiled server and CLI targets that have no `dart:mirrors`. That constraint is why the store resolves entities through an explicit descriptor rather than a runtime type switch, and why the reactive graph is rooted on a weak-keyed owner rather than a global registry.

```mermaid
graph LR
    subgraph Kernel["zuraffa_core public surface"]
        F["Failures<br/>Result / AppFailure"]
        U["Use cases<br/>ZfaUseCase + 3 siblings"]
        S["Signals<br/>Signal / Computed / Effect"]
        ST["Store<br/>ZfaStore / ZfaTypeRegistry"]
        P["Pipeline<br/>ZfaMiddleware onion"]
        D["Durability<br/>WAL / Outbox / Supervisor"]
        C["Context<br/>ZfaContext / Cancellation / Budget"]
    end
```

The kernel's dependency floor is enforced by CI, not convention. The only permitted runtime packages are `zorphy_annotation`, `meta`, and `logging`; a release test fails closed on any other runtime dependency — in particular `analyzer`, `code_builder`, `build_runner`, `http`, or any DI/service-locator package. This is what keeps Layer 1 usable as the base of an AOT fleet.

Sources: [AGENTS.md](AGENTS.md#L8-L10), [pubspec.yaml](pubspec.yaml#L8-L11), [README.md](README.md#L383-L390)

## Layer 2 — The Generator That Targets Kernel Descriptors

Layer 2 is `zuraffa_codegen`, a build-time tool that reads the kernel's descriptor types and emits 100% `code_builder` output. The critical property is directional: the generator does not define its own runtime vocabulary and ask the kernel to conform — it consumes the descriptors the kernel already declares. This is why the kernel can claim that a runtime change "lives here or it does not exist": the generator has no independent runtime surface to drift from.

Sources: [README.md](README.md#L5-L10), [AGENTS.md](AGENTS.md#L5-L6)

The kernel carries two purpose-built seams that the generator codes against. The first is the **versioned plugin contract**, `ZfaPluginContract`, which lets an external plugin be loaded by the codegen host over stdio JSON-RPC against a stable, pinned ABI. The contract advertises `pluginApiVersion = 1`; a plugin whose wire form advertises a different version is refused at the boundary (`fromWire` answers `null`) rather than loaded against an incompatible protocol, so a breaking change to the seam is always a deliberate version bump.

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L1-L26), [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L61-L83)

The second seam is the **self-host descriptor vocabulary**. `ZfaLayerSpec` is the single descriptor a Layer 2 self-host factory reads to emit a host — which persistence backend, which capability services, which replica link, and how the DI bootstrap, testing contract, and Flutter bridge are wired. Its sub-descriptors are enums and `@immutable` value objects consumed at codegen time as plain Dart values, and the capability contracts (`ClockService`, `RandomIdService`, `CryptoHashService`, `I18nService`, `SessionService`) are pure interfaces a generated host supplies concrete providers for.

| Seam | Type | Consumed by Layer 2 to | Wire form |
| --- | --- | --- | --- |
| Plugin ABI | `ZfaPluginContract` | load external plugins over stdio JSON-RPC | `toWire`/`fromWire`, version-pinned |
| Self-host spec | `ZfaLayerSpec` + sub-descriptors | emit a composition root, DI, testing + Flutter bridge | in-memory Dart values (no codec yet) |
| Capability contracts | `ClockService` et al. | bind platform providers behind stable interfaces | pure interfaces |
| Entity descriptor | `ZorphyEntityDescriptor` | emit entities the store can address without reflection | `static const` per generated entity |

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L1-L13), [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L204-L241), [zfa_services.dart](lib/src/service/zfa_services.dart#L1-L9)

## Layer 3 — Generated Apps, UI and Plugins

Layer 3 is the fleet the generator emits: `zuraffa`, `zuraffa_flutter`, and every `zuraffa_*` plugin. None of this code is written by hand; it is the `code_builder` output of Layer 2, and it depends on Layer 1 at runtime. The `example/` directory in this repository is a faithful, self-contained preview of what Layer 3 looks like, because its domain types are *real Zorphy v3 declarations* run through the generator rather than hand-written stand-ins.

Sources: [README.md](README.md#L60-L74), [example/README.md](example/README.md#L40-L51)

The clearest illustration is the entity. The application author writes only the abstract declaration — a principal key and a few fields — and the generator emits everything the kernel needs to store, query, diff, patch, and wire-encode it. In the example, `$Product` is declared with `@ZorphyEntity(principalKey: #id)`, and `build_runner` emits the concrete `Product` class carrying its `static const descriptor`, `ProductFields`, `ProductPatch`, `ProductMockData`, and `ProductWireFixtures`.

```dart
// example/lib/product.dart — the ONLY hand-written part (Layer 3 input)
@ZorphyEntity(principalKey: #id)
abstract class $Product {
  String get id;
  String get name;
  double get price;
}
```

```dart
// example/lib/product.g.dart — EMITTED by the generator, never hand-edited
final class Product implements ZorphyEntityBase<String> {
  static const ZorphyEntityDescriptor<Product> descriptor = _ProductDescriptor._();
  String get principalKey => id;
  // ... equality, copyWith, fromWire codec, field lenses — all generated
}
```

Sources: [product.dart](example/lib/product.dart#L1-L12), [product.g.dart](example/lib/product.g.dart#L1-L40), [example/README.md](example/README.md#L45-L51)

The kernel closes the reflection gap through one more explicit seam that connects Layer 3 back to Layer 1: the `ZfaTypeRegistry`. Because AOT has no `dart:mirrors`, a generic store cannot discover an entity's descriptor from its type at runtime. Instead, each generated entity carries a `static const <Entity>descriptor`, and the application registers those descriptors once at startup. The store then resolves any entity's principal key, fields, diff, patch, and wire codec purely through the registered `ZorphyEntityDescriptor` — no `runtimeType` switch, valid under AOT.

Sources: [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L5-L20), [zfa_type_registry.dart](lib/src/store/zfa_type_registry.dart#L32-L58)

## How the Layers Move Together

The three layers are **version-locked**: they move together on the `8.0.0-dev.N` prerelease line, and the whole v8 fleet shares one version number. A release is cut by the fleet's own scripts rather than by hand-editing a `pubspec.yaml`, and the dependency floor follows the same line (`zorphy: ^3.0.0-dev.N`, never `^2.x`). This lock is what makes the "generated from the kernel" promise safe — a generated app is always built against the exact kernel version whose descriptors it targets.

Sources: [README.md](README.md#L418-L434), [AGENTS.md](AGENTS.md#L24-L26)

Two hard rules protect the boundary between the layers. First, generated files are never patched by hand: a `.zorphy.dart` or `.g.dart` file is regenerated with `dart run build_runner build`, never edited. Second, the kernel's public surface is an allowlist pinned by a release test, so adding an export — widening the surface the generator can target — is a deliberate act that updates the test in the same change.

Sources: [README.md](README.md#L410-L416), [AGENTS.md](AGENTS.md#L10-L13)

## Suggested Reading Progression

Now that the three layers and their seams are clear, the natural next step is to understand the rules that keep the boundary intact — the dependency floor, sealed-by-default types, and the allowlisted surface — in [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface). From there, descend into Layer 1 itself, starting with the sealed result union in [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy). To see how the generator's plugin and self-host seams are versioned in detail, continue to [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi) and [Layer Spec Descriptors and Capability Services for Self-Host Generation](31-layer-spec-descriptors-and-capability-services-for-self-host-generation).