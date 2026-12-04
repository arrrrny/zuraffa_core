A **link** is Zuraffa's full-duplex streaming transport for `ZorphyPatch` deltas crossing a boundary (ZFC-011). Where the [Offline-First Sync Outbox and Three-Way Patch Merging](26-offline-first-sync-outbox-and-three-way-patch-merging) covers the *stateful* reconcile-on-reconnect path, the link covers the *live* path: a replica and its origin exchange patches continuously, in order, over one of three interchangeable transports — same-isolate loopback, isolate port pair, or cross-process socket — without the application code changing. This page dissects the link contract, the shared plumbing every transport reuses, the wire framing and guarded decoding that keep the boundary typed, and the two distinct backpressure mechanisms (the sender gate and the bounded-buffer policy) that prevent a fast producer from exhausting memory.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L11-L54)

## The Link Contract: Three Guarantees, One Interface

`ZfaLink<T>` is deliberately an `abstract interface class`, not a `sealed` type. The kernel is reflection-free and layer-pinned (AGENTS.md rule 1), and the Layer 3 link factory (`zuraffa_codegen` #105) emits concrete transports that `implements ZfaLink` from a *different* library — a `sealed` type would forbid that cross-library implementation. Keeping it an `interface` (rather than an open class) forces an external type to implement all three members itself instead of inheriting the kernel's private transport base, so the *contract* is implementable across a boundary while the *plumbing* stays private. Every implementation honours three guarantees: **in order** (patches sent on one link arrive on `patches` in send order), **backpressure** (a `send` completes only when the transport accepts the frame, so a paused consumer holds the producer back), and **close** (`close` completes `patches` and tears the transport down; sending after close and closing twice are both no-ops).

| Member | Signature | Role |
| --- | --- | --- |
| `patches` | `Stream<ZorphyPatch<T>>` | The received patches, in send order. Single-listen. |
| `send` | `Future<void> send(ZorphyPatch<T>)` | Sends one patch; completes when the frame is accepted. |
| `close` | `Future<void> close()` | Completes `patches` and releases the transport. Idempotent. |

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L19-L54)

## The Shared Base: One Gate, One Guard, One Close

All three concrete transports extend a single private base, `_ZfaLinkBase<T>`, which owns the incoming `StreamController`, the backpressure gate, and graceful close; a subclass supplies only `_writeFrame` (hand one wire frame to the wire) and `_dispose` (tear the wire down). The base's `send` is where the backpressure guarantee lives: it reads the `_paused` completer and, if the consumer has paused, `await`s it before writing — and critically re-checks `_closed` *after* the await, because `close()` may have run while the send was parked. This double-check is what prevents a frame from ever being written to a disposed transport.

The `close` path is engineered against two subtle hangs. First, it completes any `_paused` gate so a suspended `send` wakes, re-checks `_closed`, and no-ops rather than hanging forever (its `onResume` may never fire once the stream closes). Second, it calls `_controller.close()` but *intentionally does not await* the controller's done future — a single-subscription controller with no listener never drains the done event, so awaiting it would hang a sender-side close; a listening consumer still gets the done on the next microtask. The `receive` method is the single guarded entry point for inbound frames and the subject of the next section.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L56-L151)

## Wire Framing and Guarded Decoding

The kernel forbids raw casts and parse errors from crossing the boundary (AGENTS.md rule 4), so every inbound frame — whatever its native shape — funnels through `receive`, which normalizes three input forms and decodes them under one `try/catch`. A `String` is `jsonDecode`d as text; a `List<int>` is `utf8.decode`d *inside* the guard so malformed UTF-8 becomes a typed failure rather than an escaping `FormatException`; anything else is treated as an already-decoded wire map (the loopback and isolate case). The decoded map is passed to the caller-supplied `ZfaPatchDecoder<T>` — the same seam a generated `<Entity>Patch.fromWire` is — and any failure at any step is emitted as an `AppFailure` on the stream via `_controller.addError`, never thrown from the listener.

`SocketZfaLink` adds one transport-specific concern the base does not: TCP is a byte stream with no message boundaries, so frames are **newline-delimited JSON**. Its listener accumulates bytes into a reassembly buffer, splits on the newline byte (`10`), and hands each complete line to `receive`, so a frame spanning several reads is reassembled before decoding. A peer that never sends a newline would grow the buffer without bound, so the link caps reassembly at `_maxFrameBytes` (1 MiB) and tears itself down with a typed `AppFailure` when exceeded — closing the same unbounded-growth hole the backpressure policy closes on the delivery side.

```mermaid
flowchart LR
    subgraph Inbound["receive(wire) — guarded"]
        A["String"] -->|jsonDecode| D["wire map"]
        B["List&lt;int&gt;"] -->|utf8.decode in guard| D
        C["already-decoded map"] --> D
        D --> E["ZfaPatchDecoder&lt;T&gt;"]
        E -->|ok| F["StreamController.add(patch)"]
        E -->|any error| G["addError(AppFailure.from)"]
    end
```

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L121-L144), [zfa_link.dart](lib/src/link/zfa_link.dart#L193-L252)

## The Three Transports and the Self-Host Descriptor

The same `ZfaLink` contract is realized over three wires, each a thin subclass supplying only `_writeFrame` and `_dispose`. `LoopbackZfaLink` writes by calling `receive` directly on the same frame — the same-isolate transport that makes tests and in-process replicas trivial. `IsolateZfaLink` sends the frame map over a `SendPort` and listens a `ReceivePort` for inbound frames, wiring the port pair in its constructor. `SocketZfaLink` encodes each frame as one `utf8` JSON line, flushes, and destroys the socket on dispose — the cross-process transport. Which transport a *generated* self-host spec uses is captured declaratively by the `ZfaLinkDescriptor` enum (`inProcess`, `isolate`, `socket`), the same three-way choice the codegen layer emits against (ZFC-020).

| Transport | `_writeFrame` | `_dispose` | Boundary |
| --- | --- | --- | --- |
| `LoopbackZfaLink` | `receive(frame)` inline | none | same isolate |
| `IsolateZfaLink` | `SendPort.send(frame)` | cancel `ReceivePort` subscription | isolate pair |
| `SocketZfaLink` | `socket.add(utf8 JSON line)` + flush | cancel subscription + `socket.destroy()` | cross-process |

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L153-L191), [zfa_layer_spec.dart](lib/src/layer/zfa_layer_spec.dart#L88-L98)

## Two Backpressure Mechanisms: The Gate and the Policy

A link guards against a slow consumer in one of two mutually exclusive ways, and understanding which is active is essential to reasoning about producer behaviour. **Without a policy**, the base pause gate is live: while the consumer has paused `patches`, a pending `send` does not complete, so a fast producer is *held back* rather than buffering without bound. **With a `StreamBackpressurePolicy`**, `patches` is piped through the policy's own bounded buffer, the base gate never fires, and `send` completes immediately — the policy, not the producer, absorbs the slowdown by dropping or failing buffered patches per its declared decision.

| Aspect | Base gate (no policy) | `StreamBackpressurePolicy` |
| --- | --- | --- |
| Who absorbs a slow consumer | the producer (`send` awaits) | the buffer (bounded) |
| `send` on a paused consumer | does not complete | completes immediately |
| Memory bound | producer held, no growth | fixed `capacity` |
| Overflow decision | none (backpressure) | `dropOldest` / `dropLatest` / `failOnOverflow` |

The three policies share one mechanism, `pipe`, which bridges the consumer's pause into an explicitly bounded buffer and applies the overflow decision only when that buffer is full. `dropOldest` evicts the oldest buffered emission (consumer catches up on the newest values); `dropLatest` drops the arriving emission (consumer keeps the head, loses the tail); `failOnOverflow` fails the stream with a typed `AppFailure.interrupted` (code `stream.backpressure.overflow`) rather than losing data silently, delivering already-accepted values ahead of the failure. Failures themselves are never buffered or dropped — a failure is not a data point to shed — they are forwarded as they arrive. Because `patches` is single-subscription and each access with a policy opens a fresh `pipe` listen, a caller must obtain `patches` once and listen once; a second listen throws `StateError`.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L82-L102), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L125-L274)

## Full-Duplex in Practice

"Full-duplex" means both endpoints hold a link and both `send` and listen simultaneously — each side's `send` writes frames the *other* side's `receive` decodes into its `patches` stream, so a single transport carries deltas in both directions at once. The isolate test makes this concrete: a spawned worker builds its own `IsolateZfaLink` over the paired ports and sends two patches that the main-isolate link receives in order, while the socket test binds a server and client, wraps each accepted/connected socket in a `SocketZfaLink`, and streams patches from sender to receiver. Because a link carries **patches, never entities**, a replica applies the same deltas the origin did, in the order they were sent — the live-streaming counterpart to the outbox's store-and-reconcile model. The two compose naturally: the outbox holds unsynced edits while offline and three-way merges them on reconnect, while a link keeps an already-connected replica current patch-by-patch.

```mermaid
sequenceDiagram
    participant A as Origin link
    participant Wire as Transport
    participant B as Replica link
    A->>Wire: send(patch) → _writeFrame
    Wire->>B: receive(frame) → decode → patches
    B->>Wire: send(patch) → _writeFrame
    Wire->>A: receive(frame) → decode → patches
    Note over A,B: both directions live on one transport
```

The public surface test pins that all three transports and the `ZfaLink` interface are exported and usable (`ZFC-011 link surface is exported`), and the external-implementation test proves a type outside the kernel's own library can satisfy the contract by delegating to a loopback — the exact seam the Layer 3 factory relies on.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L19-L44), [zfa_link_test.dart](test/unit/link/zfa_link_test.dart#L149-L182), [zfa_link_test.dart](test/unit/link/zfa_link_test.dart#L219-L252), [public_surface_test.dart](test/release/public_surface_test.dart#L234-L248)

## Where to Go Next

Having traced how live patches stream across a boundary, the natural next step is to see how the generated code that *implements* these transports is itself proven. Continue to [Seeded Mutant Harnesses, Proof Suites and the Wire Capability Matrix](29-seeded-mutant-harnesses-proof-suites-and-the-wire-capability-matrix) for how the wire capability matrix mechanically pins patch-envelope encode/decode behaviour across every field kind, then to [The Versioned Plugin Contract and Its Pinned ABI](30-the-versioned-plugin-contract-and-its-pinned-abi) and [Layer Spec Descriptors and Capability Services for Self-Host Generation](31-layer-spec-descriptors-and-capability-services-for-self-host-generation) for how the `ZfaLinkDescriptor` choice flows into self-host generation. For the store-and-reconcile counterpart to live streaming, revisit [Offline-First Sync Outbox and Three-Way Patch Merging](26-offline-first-sync-outbox-and-three-way-patch-merging); for the bounded-buffer machinery the policy reuses, see [Stream Backpressure Policies and Bounded Buffers](12-stream-backpressure-policies-and-bounded-buffers).