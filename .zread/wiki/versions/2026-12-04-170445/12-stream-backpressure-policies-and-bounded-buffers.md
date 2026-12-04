A streaming use case in Zuraffa hands the runtime a `Stream<O>` and lets the consumer pull values at its own pace — but Dart's default subscription semantics quietly assume the consumer can keep up. When it cannot, a **paused subscription buffers every upstream emission without limit**, so a fast producer behind a slow consumer grows memory without bound. This page documents the kernel's answer to that hole: the sealed `StreamBackpressurePolicy` family, the single `pipe` mechanism that enforces a bounded queue, and the two integration points — `ZfaStreamUseCase` and `ZfaLink` — that let a program declare, rather than inherit, what a slowdown produces. The scope is deliberately narrow: policy selection, buffer mechanics, overflow decisions, and the failure-forwarding contract. Cancellation checkpoints and the wider use-case template family are covered elsewhere.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L57-L101)

## The Unbounded-Buffer Problem, From First Principles

A Dart `Stream` is a *pull* contract mediated by demand: a listener that pauses its subscription signals "I cannot accept more right now," and a well-behaved source is expected to stop producing. The gap is that many real sources — a socket reader, an isolate port, a sensor — do not stop; they keep delivering into the subscription's internal queue. That queue has no ceiling. The kernel's design premise is that **backpressure must be an explicit, bounded decision**, never an emergent property of an unbounded buffer, because the only two outcomes of an unbounded queue under sustained overload are unbounded memory growth and unbounded latency. The policy type therefore exists to convert an implicit, unbounded queue into an explicit, capacity-bounded one with a declared overflow behaviour. This is the same reasoning the transport layer applies to its reassembly buffer, where a peer that never sends a frame delimiter would otherwise grow the buffer forever.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L125-L152), [zfa_link.dart](lib/src/link/zfa_link.dart#L219-L236)

## The Three Policies

`StreamBackpressurePolicy` is a `sealed` base class parameterized by a single `capacity` — the number of emissions the policy may hold while the consumer is paused. Three `final` variants cover the three meaningful responses to an overflowing bounded queue, and because the base is `sealed`, an exhaustive `switch` over the variants is the only place the overflow decision is made. The variant type is the decision; there is no runtime flag to misread.

```mermaid
classDiagram
    class StreamBackpressurePolicy {
        <<sealed>>
        +int capacity
        +pipe~T~(Stream~T~ source) Stream~T~
    }
    class DropOldest {
        +factory dropOldest({int capacity})
    }
    class DropLatest {
        +factory dropLatest({int capacity})
    }
    class FailOnOverflow {
        +factory failOnOverflow({int capacity})
    }
    StreamBackpressurePolicy <|-- DropOldest
    StreamBackpressurePolicy <|-- DropLatest
    StreamBackpressurePolicy <|-- FailOnOverflow
```

| Factory | Overflow decision | Consumer keeps | Consumer loses | Failure mode |
|---|---|---|---|---|
| `dropOldest({capacity})` | Evict the **oldest** buffered emission to make room | The newest `capacity` values | Stale head values | Silent (data shed) |
| `dropLatest({capacity})` | Drop the **arriving** emission | The oldest `capacity` values | The tail | Silent (data shed) |
| `failOnOverflow({capacity})` | Cancel the source, fail the stream | Values accepted before overflow, in order | Everything after the trigger | Typed `AppFailure.interrupted` |

The `failOnOverflow` variant is the "no silent data loss" option: it surfaces a typed `InterruptedFailure` carrying the machine code `stream.backpressure.overflow` and a message that names the exhausted capacity, rather than shedding an emission the caller never learns about. `InterruptedFailure` defaults to `isRetryable = true`, which is the correct signal for a transient overload — the consumer may re-subscribe and catch up. The two drop variants trade that safety for continuity: they never fail, they simply keep the head or the tail of the stream according to which end the application cares about.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L146-L152), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L199-L215), [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L231-L251), [app_failure.dart](lib/src/failure/app_failure.dart#L76-L81), [app_failure.dart](lib/src/failure/app_failure.dart#L229-L247)

## The Shared Mechanism: `pipe`

All three decisions funnel through one method, `pipe<T>(Stream<T> source)`, which returns a new stream backed by an explicitly bounded `List<T>` buffer and a `StreamController` whose `onPause`/`onResume`/`onListen` hooks translate the consumer's demand into buffer management. The elegance is that the *policy kind* only appears in the overflow branch; the buffering, draining, and forwarding machinery is identical across variants. Failures are handled on a separate path entirely — `onError` forwards immediately and is **never buffered, dropped, or shed**, because a failure is not a data point to discard under load.

```mermaid
flowchart TD
    A[Source emits value] --> B{Consumer paused?}
    B -- No --> C[Forward to sink immediately]
    B -- Yes --> D{Buffer has room?}
    D -- Yes --> E[Append to buffer]
    D -- No, overflow --> F{switch on policy}
    F -- DropOldest --> G[removeAt 0 then add value]
    F -- DropLatest --> H[Discard arriving value]
    F -- FailOnOverflow --> I[Cancel source, set pendingFailure]
    J[Consumer resumes] --> K[Drain buffer in order]
    K --> L{Buffer empty?}
    L -- Yes --> M[Flush pendingFailure then close, or close if source done]
    N[Source error] --> O[Forward error immediately, unbuffered]
```

The controller wiring makes the demand signal explicit: `onPause` installs a `resumeGate` completer, and while that gate is non-null the listener treats the consumer as paused and routes every arriving value through the bounded buffer. `onResume` completes the gate and calls `drain()`, which empties the buffer in acceptance order before forwarding live values again. Two ordering guarantees fall out of `drain()`: buffered values are always delivered ahead of live ones, and when the source ends while the consumer is still paused, the buffer is fully flushed before the stream closes — accepted values are never lost to an early done. For `failOnOverflow`, the pending failure is emitted only after the buffer drains, so values accepted before the overflow still arrive in order, ahead of the failure.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L159-L229)

## The Capacity Invariant

Every factory routes through `_validateBackpressureCapacity`, which rejects any `capacity < 1` with an `ArgumentError` whose message pins the rationale: a zero-capacity policy could never deliver an accepted value, so it is not a coherent buffer at all. This is a hard, eager invariant enforced at construction — not at first use — so a misconfigured policy fails at the call site that names it, and the negative/zero cases are covered exhaustively across all three variants in the test suite. The invariant is what makes `dropOldest(capacity: 1)` a meaningful "keep only the freshest value" policy rather than a degenerate no-op.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L253-L262), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L430-L459)

## Integration Point 1: `ZfaStreamUseCase`

A `ZfaStreamUseCase` accepts an optional `backpressure` argument on `call`. When present, the raw `execute` stream is passed through `backpressure.pipe(raw)` before the per-emission cancellation transform is applied. This ordering matters: the policy bounds *buffering*, but the cooperative cancellation checkpoint (`ctx.throwIfDone()`) still runs over **every delivered value**, so a context cancelled or a deadline passed mid-stream unwinds with a typed `AppFailure` regardless of which policy is in force. The result is symmetry with the sync/async/background siblings — all four run under the same cancellation contract — while the streaming sibling alone carries an explicit buffer bound. The tests confirm both behaviours end to end: `failOnOverflow` surfaces an `InterruptedFailure` through the use case, and `dropOldest(capacity: 1)` delivers only the newest emission.

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L81-L97), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L462-L524)

## Integration Point 2: `ZfaLink` Transports

A `ZfaLink` carries patches across a boundary and offers two distinct backpressure regimes. By default it uses a **producer-gating** model: while the consumer has paused `patches`, a pending `send` does not complete, so a fast producer is held back rather than buffering without bound — the base plumbing parks the send on a `resumeGate` and re-checks `_closed` after the gate opens so a frame is never written to a disposed transport. When a link is built *with* a `StreamBackpressurePolicy`, that model inverts: `patches` is piped through the policy's own bounded buffer, the base pause gate never fires, and `send` completes immediately, leaving the policy to bound, drop, or fail on the buffered patches. This is a deliberate trade of the two levers — hold the producer, or shed/fail the consumer's backlog — selected once at construction. The `SocketZfaLink` adds a second, independent bound: its newline-delimited reassembly buffer is capped at 1 MiB, and a peer that never sends a delimiter tears the link down with a typed failure rather than growing the buffer without limit.

```mermaid
sequenceDiagram
    participant Producer
    participant Link as _ZfaLinkBase
    participant Policy as StreamBackpressurePolicy
    participant Consumer
    Producer->>Link: send(patch)
    alt No policy (producer-gated)
        Link->>Link: await resumeGate while paused
        Link->>Link: writeFrame once resumed
    else With policy (buffer-bounded)
        Link->>Policy: pipe(controller.stream)
        Link-->>Producer: send completes immediately
        Policy->>Policy: buffer / drop / fail per kind
    end
    Consumer->>Policy: listen(patches)
    Policy-->>Consumer: bounded, ordered patches
```

Because a policy-backed link pipes a single-subscription controller, each access to `patches` opens one `pipe` listen; callers must obtain `patches` once and listen once, and a second listen throws `StateError`. This single-listen discipline is the same one the standalone policy tests assert when a source is listened to twice.

Sources: [zfa_link.dart](lib/src/link/zfa_link.dart#L19-L91), [zfa_link.dart](lib/src/link/zfa_link.dart#L93-L119), [zfa_link.dart](lib/src/link/zfa_link.dart#L193-L236), [zfa_link_test.dart](test/unit/link/zfa_link_test.dart#L366-L421)

## Behavioural Guarantees at a Glance

| Guarantee | Mechanism | Verified by |
|---|---|---|
| Bounded memory under overload | Explicit `List<T>` buffer capped at `capacity` | `dropOldest`/`dropLatest`/`failOnOverflow` overflow tests |
| Ordered delivery | `drain()` empties buffer in acceptance order before live values | "drains the buffer in order on resume, then forwards live" |
| No loss on early close | Buffer flushed before done when source ends while paused | "flushes the buffer before closing when the source ends while paused" |
| Failures never shed | `onError` forwards immediately, unbuffered | "forwards a source failure immediately instead of buffering it" |
| Typed overflow failure | `AppFailure.interrupted` code `stream.backpressure.overflow` | "failOnOverflow surfaces InterruptedFailure on the stream" |
| Cancellation still enforced per emission | `ctx.throwIfDone()` in the transform after `pipe` | `ZfaStreamUseCase` cancellation tests |
| Eager capacity validation | `_validateBackpressureCapacity` at construction | "refuses a capacity below 1 on every variant" |

Sources: [zfa_usecase.dart](lib/src/usecase/zfa_usecase.dart#L167-L229), [zfa_usecase_test.dart](test/unit/usecase/zfa_usecase_test.dart#L337-L428)

## Where to Go Next

Having bounded the streaming path, the natural next step is the template family that produces these streams and the cancellation contract every emission inherits — see [Use Case Templates: Sync, Async, Stream and Background](11-use-case-templates-sync-async-stream-and-background) and [Hierarchical ZfaContext and Cooperative Cancellation Checkpoints](9-hierarchical-zfacontext-and-cooperative-cancellation-checkpoints). For the transport that consumes `StreamBackpressurePolicy` in anger, continue to [Full-Duplex Patch Streaming over Link Transports](27-full-duplex-patch-streaming-over-link-transports); for the typed failure that `failOnOverflow` raises, see [The Sealed Result Union and the AppFailure Variant Hierarchy](8-the-sealed-result-union-and-the-appfailure-variant-hierarchy).