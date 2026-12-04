The Zuraffa v8 stack is generated, not hand-assembled: `zuraffa`, `zuraffa_flutter`, and every plugin are emitted by `zuraffa_codegen` **from this kernel's descriptor types**. That arrangement only works if plugin authors target something stable. The `ZfaPluginContract` descriptor (ZFC-019) is that stability anchor — a single, `const`, `@immutable` value that names the wire protocol a plugin speaks, the transport the codegen host uses to reach it, and, above all, the **pinned ABI version** (`pluginApiVersion`) against which every plugin is admitted or refused at the boundary. This page dissects that contract: what it pins, how it round-trips across the wire, and how it fails closed rather than drifting.

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L1-L19), [AGENTS.md](AGENTS.md#L5-L6)

## Why Layer 1 Owns the Plugin Seam
The architectural rule is blunt: the kernel is the **only hand-written runtime**, and if a change needs runtime behavior, it lives here or it does not exist. The plugin contract is deliberately placed in Layer 1 (`lib/src/plugin/`) rather than in the generator, because the seam a plugin author codes against must be a *stable, versioned* contract — never the generator's shifting internals. By owning the descriptor in the kernel, the ABI is pinned by the same release gates and dependency floor that govern every other runtime type, so a breaking change to the seam is a deliberate version bump rather than a silent drift.

```mermaid
graph TD
    subgraph L1["Layer 1 — Hand-Written Kernel (this package)"]
        C["ZfaPluginContract\n(pluginApiVersion = 1)"]
    end
    subgraph L2["Layer 2 — zuraffa_codegen"]
        H["Codegen Host\nloads plugin over stdio JSON-RPC"]
    end
    subgraph L3["External Plugin"]
        P["Plugin listed in zfa.yaml\nemits GeneratedFileSpec JSON"]
    end
    C -->|pins the ABI| H
    H -->|spawns + speaks json-rpc| P
    P -->|every message carries GeneratedFileSpec| H
    H -.->|reads declaration from| CFG["zfa.yaml manifest"]
```

The contract's own doc comment states the loading model precisely: the codegen host loads a plugin listed in `zfa.yaml` over **stdio JSON-RPC**, and every message the plugin exchanges carries the `GeneratedFileSpec` JSON protocol the descriptor names. The kernel therefore does not *run* plugins — it defines the vocabulary the host and plugin agree on.

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L3-L15), [AGENTS.md](AGENTS.md#L5-L6)

## The Pinned ABI: One Integer, One Source of Truth
The entire ABI reduces to a single compile-time constant. `pluginApiVersion` is `static const int` pinned to `1`, and the doc comment is explicit that this — and *only* this — is bumped when the `GeneratedFileSpec` protocol changes incompatibly. Every other field on the descriptor is fixed metadata; the version is the sole axis of compatibility.

| Pinned member | Kind | Value | Role in the ABI |
|---|---|---|---|
| `pluginApiVersion` | `static const int` | `1` | The compatibility gate; bumped only on an incompatible protocol change |
| `protocol` | `static const String` | `'json-rpc'` | The wire protocol the contract speaks |
| `transport` | `static const String` | `'stdio'` | How the codegen host reaches the plugin |
| `configKey` | `static const String` | `'zfa.yaml'` | The manifest the host reads a plugin's declaration from |
| `generatedFileSpecType` | `static const String` | `'GeneratedFileSpec'` | The JSON schema a plugin's emitted files conform to |
| `capabilities` | `static const List<String>` | `['json-rpc', 'stdio']` | What every conforming plugin advertises |

Because the descriptor is `final` and `@immutable` (AGENTS.md rule 3), it is usable as a compile-time constant (`const ZfaPluginContract()`), and its wire form is fully determined by the fields above — there is no hidden runtime state that could make two instances disagree.

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L20-L44), [AGENTS.md](AGENTS.md#L11-L11)

## The Wire Form and the Fail-Closed Boundary
The contract carries a symmetric JSON codec. `toWire()` renders the descriptor as a `Map<String, Object?>` pinned to the contract version, defensively copying the capabilities list so a caller cannot mutate the shared constant. `fromWire()` is the trust boundary: it returns the canonical `const ZfaPluginContract()` **only** when the input is a map whose `pluginApiVersion` equals the pinned value, and `null` for *any* other input — a non-map payload or a version mismatch.

```mermaid
flowchart TD
    A["fromWire(raw)"] --> B{"raw is Map<String,Object?>?"}
    B -- No --> R["return null\n(refuse at boundary)"]
    B -- Yes --> C{"raw['pluginApiVersion'] == 1?"}
    C -- No --> R
    C -- Yes --> D["return const ZfaPluginContract()\n(admit plugin)"]
    D --> E["toWire() round-trips back to the same map"]
```

This is the crux of "pinned ABI": an incompatible plugin is **refused at the boundary rather than loaded against a protocol it does not implement**. The `null` return is not an error to be caught — it is the contract's way of making a version skew unrepresentable downstream, so the host never proceeds with a plugin whose wire form advertises a different ABI.

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L61-L83)

## Value Semantics That Make the Contract a Constant
Three design choices turn the descriptor into a genuine value rather than an object with identity. First, equality is structural over the pinned ABI: `operator==` treats any two `ZfaPluginContract` instances as equal (`identical(this, other) || other is ZfaPluginContract`), and `hashCode` is `pluginApiVersion`. Because all instances are value-equal, the `other is ZfaPluginContract` branch exists specifically to cover a *non-canonical* (non-`const`) instance, since two `const` instances are always `identical` and short-circuit before reaching it. Second, `capabilities` is exposed through `List.unmodifiable`, so the advertised capability set cannot be mutated by a consumer. Third, `toString()` renders the pinned fields, giving diagnostics that name the exact ABI in play.

| Property | Implementation | Consequence |
|---|---|---|
| Equality | `identical(...) \|\| other is ZfaPluginContract` | Any two contracts are value-equal; non-const instances still compare equal |
| Hash | `pluginApiVersion` | All contracts hash identically, consistent with equality |
| Capabilities | `List.unmodifiable(_capabilities)` | Advertised set is immutable to callers |
| Construction | `const ZfaPluginContract()` | Usable as a compile-time constant |

Sources: [zfa_plugin_contract.dart](lib/src/plugin/zfa_plugin_contract.dart#L58-L98), [zfa_plugin_contract_test.dart](test/unit/plugin/zfa_plugin_contract_test.dart#L23-L34)

## How the Contract Is Pinned by the Release Gates
The descriptor does not merely *document* its ABI — the surrounding test and CI machinery enforce it. The unit suite asserts every pinned field, the round-trip, and both rejection paths (mismatched version and malformed non-map payload). The release surface test re-pins that the type is exported and that `pluginApiVersion` and the wire form both report `1`. And because `lib/src/plugin/zfa_plugin_contract.dart` is listed in `mutation-scope.xml`, the 100%-kill mutation gate treats the version check and codec as live code that must be exercised — a weakened comparison would surface as a surviving mutant rather than passing silently.

| Gate | What it pins for the contract | Location |
|---|---|---|
| Unit suite | Every field value, `toWire`/`fromWire` round-trip, version-mismatch and non-map rejection | `test/unit/plugin/zfa_plugin_contract_test.dart` |
| Public surface | Export present; `pluginApiVersion == 1`; `toWire()['pluginApiVersion'] == 1` | `test/release/public_surface_test.dart` |
| Mutation scope | Source is swept; codec and version check must be fully killed | `mutation-scope.xml` |
| Dependency floor | Only `meta` (via the four-name floor) backs the `@immutable` annotation | `test/release/dependency_boundary_test.dart` |

The contract imports only `package:meta/meta.dart` for `@immutable`, keeping it squarely inside the dependency floor (`zorphy`, `zorphy_annotation`, `meta`, `logging`) that the boundary gate enforces — the plugin seam adds no tool-time package to the runtime.

Sources: [zfa_plugin_contract_test.dart](test/unit/plugin/zfa_plugin_contract_test.dart#L4-L83), [public_surface_test.dart](test/release/public_surface_test.dart#L288-L293), [mutation-scope.xml](mutation-scope.xml#L37-L37), [dependency_boundary_test.dart](test/release/dependency_boundary_test.dart#L26-L31)

## Where the Contract Sits in the Codegen Seam
The plugin contract is the *external* ABI; its sibling in the same release line is the *internal* self-host vocabulary. `ZfaLayerSpec` (ZFC-020) is the descriptor a Layer 2 self-host factory reads to emit a host — persistence backend, capability services, replica link, DI bootstrap, testing contract, and Flutter bridge. The distinction is deliberate: `ZfaPluginContract` crosses a **wire** (JSON-RPC over stdio) and therefore carries a `toWire`/`fromWire` codec and a pinned version, whereas `ZfaLayerSpec` is consumed at codegen time as an immutable Dart value and, per its own header, serializes across no wire yet. Understanding this split is the key to the two Codegen Seams pages: the plugin contract governs *third-party* extensions, while the layer spec governs *self-host* generation.

Sources: [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L1-L13), [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L204-L241), [CHANGELOG.md](CHANGELOG.md#L22-L23)

## Next Steps
- Continue to [Layer Spec Descriptors and Capability Services for Self-Host Generation](31-layer-spec-descriptors-and-capability-services-for-self-host-generation) to see the internal counterpart to this external ABI.
- Review [Non-Negotiable Rules: Dependency Floor, Sealed Types, Allowlisted Surface](7-non-negotiable-rules-dependency-floor-sealed-types-allowlisted-surface) for why the contract is `final`/`@immutable` and confined to the floor.
- See [CI Merge Gates: Invariants, 100% Coverage and Mutation Sweeps](32-ci-merge-gates-invariants-100-coverage-and-mutation-sweeps) for the machinery that keeps the pinned ABI honest.
- Revisit [The Three-Layer Stack: Kernel, Generator, Generated Apps](6-the-three-layer-stack-kernel-generator-generated-apps) for the architecture that motivates a Layer-1-owned seam.