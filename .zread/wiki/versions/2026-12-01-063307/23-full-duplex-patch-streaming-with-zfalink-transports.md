The link layer is the kernel's only **outbound** boundary: a single source file that defines one sealed abstraction, `ZfaLink<T>`, and three concrete transports that carry `ZorphyPatch` deltas — never entities — between two replicas. Everything unusual about this module follows from that restriction. Because a link ships *deltas*, a receiving replica applies exactly what the origin applied, in the order it was sent, and therefore converges without any state transfer or snapshot protocol. Because the kernel is reflection-free and its public surface is a pinned allowlist, the abstraction is `sealed` and the only caller-supplied part is a **decoder tear-off**. This page dissects the contract, the shared plumbing that implements it once, the three transports that reuse it, and the failure and framing behavior that makes the boundary safe under AOT. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L10-L42), [zuraffa_core.dart](../../../../lib/zuraffa_core.dart#L17-L17)

## The Contract: Deltas, Not Entities

`ZfaLink<T>` exposes exactly three members — `patches`, `send`, `close` — and the doc comment pins three behavioral clauses that every implementation honours. These clauses are the whole specification; there is no configuration surface, no retry policy, and no delivery guarantee beyond them.

| Clause | Promise | Mechanism that enforces it |
| --- | --- | --- |
| **In order** | `send` calls on one link surface on `patches` in the same order | A single FIFO `StreamController` per link; frames are appended in call order |
| **Backpressure** | `send` completes only when the transport accepted the frame; a paused consumer parks a pending `send` instead of buffering without bound | `onPause`/`onResume` drive a `Completer` gate awaited inside `send` |
| **Close** | `close` completes `patches` and tears the transport down; send-after-close and double-close are no-ops | A `_closed` flag checked both before and after the gate await |

The type parameter is the **entity type the patch applies to**, not the wire type: the wire form is always a `Map<String, Object?>`, and `T` exists only so the decoder can rebuild a typed patch and a store adapter can apply it. Note also what the contract deliberately omits: there is no acknowledgement of *application*, no replay buffer, no dedupe, and no cross-link ordering. A link is a pipe with flow control, and the durability, deduplication, and reconciliation concerns live in the layers around it. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L18-L42), [zfa_store_adapter.dart](../../../../lib/src/store/zfa_store_adapter.dart#L60-L64)

## Transport Anatomy: One Base, Two Hooks, Three Transports

The three transports share all of their behavior. `_ZfaLinkBase` — private to the library — owns the incoming stream, the backpressure gate, and graceful close; a concrete transport supplies only `_writeFrame` (hand one wire frame to the wire) and `_dispose` (tear the wire down), and feeds received bytes back through `receive`. This is a **template-method** split: the invariant half is written once and cannot drift between transports, and the variable half is two async functions.

```mermaid
classDiagram
    class ZfaLink~T~ {
      <<sealed>>
      +Stream~ZorphyPatch~T~ patches
      +send(ZorphyPatch~T~ patch) Future~void~
      +close() Future~void~
    }
    class _ZfaLinkBase~T~ {
      <<abstract>>
      -ZfaPatchDecoder~T~ _decoder
      -StreamController _controller
      -Completer _paused
      -bool _closed
      #receive(Object? wire) void
      #_writeFrame(Map frame) Future~void~
      #_dispose() Future~void~
    }
    class LoopbackZfaLink~T~
    class IsolateZfaLink~T~
    class SocketZfaLink~T~
    ZfaLink <|.. _ZfaLinkBase
    _ZfaLinkBase <|-- LoopbackZfaLink
    _ZfaLinkBase <|-- IsolateZfaLink
    _ZfaLinkBase <|-- SocketZfaLink
```

The sealing has a consequence worth stating explicitly for advanced readers: because `ZfaLink` is `sealed` and the shared base is private, **no code outside this library can implement the interface**. Adding a fourth transport is a kernel change that must update the pinned public surface in the same PR, which is precisely the intent of the allowlist and sealed-by-default rules. The designed extension point is not the interface but the *decoder*: a generated `<Entity>Patch.fromWire` is injected per link, so a new entity type needs no kernel change at all. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L33-L57), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L120-L125), [AGENTS.md](../../../../AGENTS.md#L10-L11), [public_surface_test.dart](../../../../test/release/public_surface_test.dart#L178-L194)

## The Decoder Seam: Reflection-Free by Construction

`ZfaPatchDecoder<T>` is a one-argument function from a wire map to a typed patch. The kernel cannot rebuild a patch from a runtime type — `dart:mirrors` does not exist under AOT — so the caller supplies the same seam a generated `<Entity>Patch.fromWire` is, and **every** transport decodes through it, without exception. The wire map itself is the patch's own `toWire()` output: a bare map keyed by field name, carrying only the fields the patch touches. Envelope metadata (`entityType`, `patchKind`, `ops`, `principalKey`) is a separate upstream concern with reserved keys, which is why a link frame can be the bare map with no ambiguity. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L10-L16), _`ZorphyPatch.toWire` in `zorphy_annotation` 3.0.0-dev.10 (`lib/src/patch.dart`)_

`receive` is the single ingress point and it is deliberately polymorphic about the frame's representation, because the three transports hand it three different things: a loopback passes the already-decoded map, an isolate passes a copied map (or a raw JSON string, if the peer sent text), and a socket passes raw `List<int>` bytes. All three converge on the same guarded decode path, so a malformed frame from *any* transport produces the same typed outcome rather than a transport-specific exception. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L95-L118), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L198-L216)

## Backpressure: The Consumer's Pause Is the Flow-Control Signal

The gate is not a queue with a high-water mark; it is the stream's own pause state, mirrored into a `Completer`. The constructor wires `onPause` to create a fresh gate and `onResume` to complete and clear it, and `send` captures the current gate, awaits it if present, then **re-checks `_closed`** before writing. That second check is the subtle part: `close()` may have run while the send was parked, and `onResume` may never fire once the stream is closed, so without the re-check a suspended send would either hang forever or write to a disposed transport.

```mermaid
sequenceDiagram
    participant P as Producer
    participant L as _ZfaLinkBase
    participant C as Consumer (patches)
    C->>L: pause()
    L->>L: _paused = Completer()
    P->>L: send(patch)
    L->>L: gate != null → await gate.future
    Note over P,L: send is parked; no frame written
    C->>L: resume()
    L->>L: _paused.complete(); _paused = null
    L->>L: re-check _closed
    L->>L: _writeFrame(patch.toWire())
    L-->>P: send completes (frame accepted)
```

Two practical corollaries follow. First, `send` completing means the *transport* accepted the frame — for the socket that is a `flush()`, for the isolate a `SendPort.send`, for the loopback a completed decode — and never that the peer has applied it. Second, the gate is driven solely by the consumer of `patches`: a link whose `patches` stream has no listener never pauses, so a fast producer on a loopback or isolate link is limited only by the event loop, while the socket path additionally inherits TCP flow control through the awaited flush. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L49-L76), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L209-L213), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L70-L89)

## Close: Idempotent, Non-Hanging, and Order-Preserving

`close()` sets the flag first, releases any parked send by completing the gate, awaits `_dispose()`, and only then closes the controller. The ordering matters: teardown precedes stream completion so no frame can be delivered after the wire is gone. The most interesting decision is that the controller's **done future is intentionally not awaited** — a single-subscription controller with no listener never drains the done event, so awaiting it would hang a sender-side close. A consumer that *is* listening receives the done on the next microtask, which is exactly what the tests assert with a `Completer` and a timeout. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L78-L93), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L91-L121)

Because the controller is created with the default (single-subscription) constructor, **one link serves exactly one consumer**. A second `listen` on `patches` throws, and there is no broadcast fan-out mode; a topology that needs two consumers must terminate two links or fan out downstream of a single listener. Likewise, `addError` does not close the stream, so a malformed frame surfaces as a typed error and the link stays usable — the single exception being the frame-size teardown, which errors *and* closes. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L49-L65), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L187-L198)

## Failure Normalization at the Wire Boundary

`receive` wraps decode in a single `try` with an `on Object` clause and converts anything thrown into `AppFailure.from(error, stackTrace)` on the stream. This is the boundary rule applied literally: a raw `FormatException`, a `CastError` from a non-map payload, or an exception raised inside a user-supplied decoder never escapes the listener — it arrives as a typed, wire-safe failure, while the original error and its stack trace go to the structured `zuraffa_core.failure` logger so the throw site survives for root-cause analysis.

| Malformed input | Where it is caught | Surfaced as |
| --- | --- | --- |
| Non-JSON text on a socket frame | `jsonDecode` inside `receive` | `AppFailure` on `patches` |
| Invalid UTF-8 byte sequence | `utf8.decode` inside the same guard | `AppFailure` on `patches` |
| Valid JSON that is not an object (`[1,2,3]`) | the `.cast<String, Object?>()` | `AppFailure` on `patches` |
| Decoder throws on a well-formed map | the same guard, around `_decoder(...)` | `AppFailure` on `patches` |
| Frame exceeding the reassembly bound | explicit size check in the socket listener | `AppFailure` **plus** link teardown |

The invalid-UTF-8 case is the reason the byte decode lives *inside* the guard rather than in the socket listener: a `FormatException` thrown from a stream listener would otherwise escape into the zone as an uncaught async error. Each row above is pinned by a dedicated test, including the size-bound case, which additionally asserts that a non-null stack trace reaches the failure log. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L95-L118), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L254-L301), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L303-L343), [app_failure.dart](../../../../lib/src/failure/app_failure.dart#L12-L15)

## The Three Transports Compared

All three are `final class`es over the same base, so they differ only in frame encoding, the origin of flow control, and teardown. The loopback link is the same-isolate transport used for tests and in-process topologies; the isolate link crosses a `SendPort`/`ReceivePort` pair; the socket link crosses a process boundary.

| Transport | Frame handed to `_writeFrame` | Ingress | Flow control | `_dispose` |
| --- | --- | --- | --- | --- |
| `LoopbackZfaLink` | the wire map, looped straight back into `receive` | self-call | consumer pause only | none |
| `IsolateZfaLink` | the wire map, sent over the `SendPort` | `ReceivePort.listen(receive)` | consumer pause only | cancels the incoming subscription |
| `SocketZfaLink` | `jsonEncode(frame)` + `\n`, then `flush()` | byte chunks → newline reassembly → `receive` | consumer pause **and** TCP backpressure | cancels the subscription and destroys the socket |

Two constraints are inherited from the imports rather than from any policy: `dart:io` and `dart:isolate` make this module **VM/native-only**, so a web build of a generated app can use the store, signals, and outbox but not `SocketZfaLink` or `IsolateZfaLink`. And because the isolate path ships the map by value through a port while the socket path JSON-encodes it, a frame must be **JSON-shaped** — a patch carrying a non-encodable value is a programming error that will surface at the transport, not a link configuration problem. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L1-L4), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L127-L162), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L149-L182)

## Socket Framing: Newline-Delimited JSON with a Bounded Reassembly Buffer

The socket transport is the only one that must reassemble frames, because a byte stream has no message boundaries: one sent patch is one JSON line, and the receiver accumulates chunks into a buffer, repeatedly locating the newline byte (`10`), slicing out a complete line, and handing the **raw line bytes** to `receive` so UTF-8 decoding stays inside the guarded path. A peer that never sends a newline would grow that buffer without bound, so the listener caps reassembly at `_maxFrameBytes` (1 MiB), and on breach it clears the buffer, emits a typed `AppFailure` built from a `StateError`, and closes the link. The operational consequence is direct: **a patch whose wire form exceeds ~1 MiB cannot be streamed** and must be split upstream into smaller deltas. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L164-L204), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L209-L219)

## Composing a Full-Duplex Replica

"Full-duplex" is not a distinct class — it is what you get when **each peer constructs its own link over the shared channel**. Each side has an independent `_controller`, an independent gate, and an independent `_closed` flag, so both directions stream concurrently and a pause on one direction does not block the other. The kernel ships the transport only; the replica wiring (receive → decode → apply) is caller-side composition, and the natural sink is the store adapter's `patch(key, patch)`, which already answers a typed `Result` and reports an absent key as `store.missing`.

```mermaid
flowchart LR
    subgraph PeerA["Replica A"]
        A1["Local edits"] --> A2["ZfaLink.send"]
        A3["patches listener"] --> A4["ZfaStoreAdapter.patch(key, patch)"]
    end
    subgraph PeerB["Replica B"]
        B1["Local edits"] --> B2["ZfaLink.send"]
        B3["patches listener"] --> B4["ZfaStoreAdapter.patch(key, patch)"]
    end
    A2 -->|"wire frames A→B"| B3
    B2 -->|"wire frames B→A"| A3
    A4 --> A5["ZfaStore revision++<br/>signals recompute"]
    B4 --> B5["ZfaStore revision++<br/>signals recompute"]
```

Because both directions carry deltas, an offline period on either side is handled by the same two primitives the sync layer already provides: queue local edits in the outbox while the link is down, then stream the merged patches when it returns. The link deliberately knows nothing about that reconciliation — it carries whatever patch it is handed, in order, once. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L18-L42), [zfa_store_adapter.dart](../../../../lib/src/store/zfa_store_adapter.dart#L52-L67), [zfa_sync_outbox.dart](../../../../lib/src/sync/zfa_sync_outbox.dart#L73-L109)

## Operational Invariants and Known Limits

The link's guarantees are narrow by design, and most production incidents at this layer come from assuming guarantees it never offered. The checklist below is the set of properties a caller may rely on, paired with the property it must not assume.

| Do rely on | Do not assume |
| --- | --- |
| Per-link FIFO delivery of sent patches | Any ordering *between* two different links |
| Typed `AppFailure` for every malformed frame | That an error closes the link (it does not, except on size breach) |
| `close()` idempotence and send-after-close as a no-op | That `send` completing means the peer applied the patch |
| One consumer per link | Broadcast fan-out from a single `patches` stream |
| Patches, never entities, on the wire | Replay, dedupe, or exactly-once semantics |
| ~1 MiB maximum socket frame | Streaming an arbitrarily large single patch |

The absence of replay and dedupe is not an oversight: durability is the WAL's job, duplicate suppression is the dedupe middleware's job, and three-way reconciliation is the outbox's job. Keeping the link a pure ordered pipe with flow control is what lets those layers be reasoned about independently — and what makes the transport testable with a loopback link and a `Completer` rather than a network. Sources: [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L18-L32), [zfa_link.dart](../../../../lib/src/link/zfa_link.dart#L202-L204), [zfa_link_test.dart](../../../../test/unit/link/zfa_link_test.dart#L49-L68)

## Where to Go Next

The link is the wire half of the durability arc; the reconciliation half is [Offline-First Sync: ZfaSyncOutbox and Three-Way Patch Merging](22-offline-first-sync-zfasyncoutbox-and-three-way-patch-merging.md), and the local durability that precedes any send is [Write-Ahead Logging with ZfaWalJournal and ZfaSupervisor](21-write-ahead-logging-with-zfawaljournal-and-zfasupervisor.md). For the patch algebra and wire codecs a frame is built from, see [PatchDraft Composition and AsyncSlice Wire Codecs](11-patchdraft-composition-and-asyncslice-wire-codecs.md); for the failure vocabulary that crosses the boundary, see [Sealed Result and AppFailure Type Hierarchy](06-sealed-result-and-appfailure-type-hierarchy.md); for the store that applies a received delta, see [ZfaStore Normalization, Reactive Revisions, ZfaQuery, and ZfaDocument](15-zfastore-normalization-reactive-revisions-zfaquery-and-zfadocument.md) and [Store Adapters and Fault Injection](16-store-adapters-and-fault-injection.md). The proof harness that fuzzes malformed wire into typed failures is covered in [Proof Primitives: Virtual Clock, Leak Detector, Fuzz Runner, and Differential Gate](24-proof-primitives-virtual-clock-leak-detector-fuzz-runner-and-differential-gate.md), and the coverage and mutation gates that police this file in [CI Merge Gates: Invariants, 100% Coverage, and Mutation Testing](26-ci-merge-gates-invariants-100-coverage-and-mutation-testing.md).