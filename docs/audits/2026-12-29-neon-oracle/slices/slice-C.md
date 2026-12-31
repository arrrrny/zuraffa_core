# Slice C Audit Report — Pipeline, Middleware, Resilience, TokenRefresh, ReactionBus, Proof Harness @ `6c702ba`

**Scope**: 24 files / 7,951 LOC total — 19 hand-written files (3,308 LOC: `lib/src/runtime/pipeline/` 11 files / 2,115 LOC; `lib/src/runtime/proof/` 8 files / 1,193 LOC) + 5 generated `*.zorphy.dart` parts (4,643 LOC).
**Verified against**: `zuraffa_core@8.0.0-dev.70` (`6c702ba`), Dart SDK `3.14.0`, `zorphy_annotation@3.11.7` (`.pub-cache` source read directly), `lints@6.1.0`, `analysis_options.yaml` (`strict-casts`, `strict-inference`, `strict-raw-types`), `AGENTS.md`.
**Excluded open issues**: `#624`, `#629`, `#637`, `#638`, `#639`, `#640`, `#643` (and full open-issues index `#451`–`#656`).

---

## 1. Architectural Strengths & Design Weaknesses (SWOT Input)

### Strengths
- **Deterministic virtual-clock design**: `RetryMiddleware`, `CircuitBreakerMiddleware`, `BulkheadMiddleware`, `RateLimitMiddleware`, and `ZfaReactionBus` route time through `ZfaClock` (`zfa_clock.dart`, `zfa_virtual_clock.dart`); `RateLimitMiddleware._refill` handles backward NTP steps (`zfa_resilience_middlewares.dart:494-497`).
- **Sound `BulkheadMiddleware` queue/race bookkeeping**: `_abort` atomically removes waiters from `waiting` before completing with `ZfaContextAbortedException`; `finally` always detaches cancel listeners, cancels deadline timers, and releases `ownsSlot` (`zfa_resilience_middlewares.dart:301-387`).
- **Bounded reaction-bus buffer & cycle/depth guards**: `ZfaReactionBus` enforces `maxCascadeDepth`, per-reaction `maxDepth`, `retryKey` cycle identity, `maxBufferedRuns` FIFO overflow eviction, and monotonic non-reused auto `reactionId`s (`zfa_reaction_bus.dart`, `zfa_reaction_bus_cascade.dart`).
- **Zorphy archetype discipline**: Proof report/row types are `@ZorphyValue` archetypes with generated wire codecs and 1:1 contract tests (`test/contracts/src/runtime/proof/`), zero `StringBuffer` in `lib/`, and all 19 hand-written files in `mutation-scope.xml`.

### Design Weaknesses
- **Split-brain error normalization across boundaries**: `ZfaUseCase.call` (`zfa_usecase.dart:61-64`) delegates raw-error normalization to "the pipeline", and `ZfaReactionBus._dispatch` + `ZfaDefaultController` catch `on Object`, but `ZfaPipeline.run` and `TelemetryMiddleware` do not — causing raw throws to escape pipelines and blind telemetry.
- **Inconsistent `ZfaContext` abort conventions across middlewares**: `BulkheadMiddleware`/`RetryMiddleware` throw `ZfaContextAbortedException`; `RateLimitMiddleware` (#640) returns `Err`; `DedupeMiddleware`, `TokenRefreshMiddleware`, and `CircuitBreakerMiddleware` skip entry `abortFailure` checks altogether.
- **Harness-honesty gaps (`L16`) in `lib/src/runtime/proof/`**: All three test-oracle harnesses (`ZfaWireBoundaryProof`, `ZfaWorldDifferentialGate`, `ZfaBoundaryFuzzRunner`) can produce false passes or false failures on real Zuraffa types (`Result.err`, JSON wire `Duration`/`Uri`, nullable `Map`, `@ZorphyField(wireName: ...)`).
- **Single-match reaction choreography**: `ZfaReactionBus._firstMatch` (`zfa_reaction_bus_cascade.dart:219-224`) silently shadows later reactions registered for the same `(I, O)` pair (no fan-out and no duplicate-pair diagnostic).

---

## 2. Verified, High-Confidence NEW Gaps

### 1. `ZfaPipeline.run` lets raw exceptions escape `Future<Result<O, AppFailure>>` — **High**
- **Location**: `lib/src/runtime/pipeline/zfa_middleware.dart:97-107` (`ZfaPipeline.run`); contradicts `lib/src/runtime/usecase/zfa_usecase.dart:61-64` and `AGENTS.md` rule 4.
- **Defective code**:
  ```dart
  try {
    return await next(input, context);
  } on ZfaContextAbortedException catch (aborted) {
    return Err<O, AppFailure>(aborted.failure);
  } on AppFailure catch (failure) {
    return Err<O, AppFailure>(failure);
  }
  ```
- **Mechanism & failure**: No `on Object` catch. Because `ZfaUseCase.call` (`zfa_usecase.dart:61-64`) explicitly leaves raw-error normalization to "the pipeline", composing `ZfaPipeline` over any `ZfaUseCase` (or throwing `PolicyMiddleware.decide`) lets `TimeoutException`/`SocketException`/`FormatException`/`StateError` escape uncaught (100% of raw throws). Siblings `ZfaReactionBus._dispatch` (`zfa_reaction_bus_cascade.dart:211-215`) and `ZfaDefaultController._dispatchNow` (`zfa_controller.dart:183-187`) both normalize `on Object`.
- **Mask**: `test/unit/zfa_middleware_test.dart:260-276,887-912` only throw `AppFailure` and `ZfaContextAbortedException`.
- **Single-PR fix**: Add `on Object catch (error, stackTrace) { return Err<O, AppFailure>(AppFailure.from(error, stackTrace)); }` in `ZfaPipeline.run`, update `PolicyMiddleware` doc comment (`zfa_middlewares.dart:31-35`), and add raw-throw tests in `test/unit/zfa_middleware_test.dart`.

### 2. `TelemetryMiddleware` drops `'error'` callback and OTel span on any thrown `ZfaContextAbortedException` / `AppFailure` — **High**
- **Location**: `lib/src/runtime/pipeline/zfa_middlewares.dart:234-252` (`TelemetryMiddleware.intercept`).
- **Defective code**:
  ```dart
  onEvent?.call('start', context);
  final started = context.clock.now;
  final result = await next(input, context);
  final ok = result is Ok<O, AppFailure>;
  onEvent?.call(ok ? 'ok' : 'error', context);
  instrumentation?.record(...);
  ```
- **Mechanism & failure**: Unwrapped `await next(...)`. In the canonical outermost-telemetry pipeline (`[TelemetryMiddleware, RetryMiddleware / BulkheadMiddleware, ...]`), every cancelled/expired/over-budget pass throws `ZfaContextAbortedException` (`zfa_middlewares.dart:133`, `zfa_resilience_middlewares.dart:301`) which bypasses lines 239–251 before `ZfaPipeline.run` converts it to `Err` — emitting an orphaned `'start'` and **zero** OTel spans on 100% of aborted/throwing passes. Contrast `CircuitBreakerMiddleware` (`zfa_resilience_middlewares.dart:133-159`).
- **Mask**: `test/unit/pipeline/telemetry_wiring_test.dart:9-62` and `test/unit/pipeline/zfa_middlewares_test.dart:335-385` only return `Ok`/`Err` from `next`.
- **Single-PR fix**: Wrap `await next(input, context)` in `try / on Object` to emit `'error'` and record an error span before rethrowing; test `TelemetryMiddleware` wrapping `RetryMiddleware` + cancelled context.

### 3. `intentDigest` ignores `ZorphyIntentDigestible.intentDigest()`, collapsing generated `@ZorphyIntent`s onto raw 32-bit `hashCode` — **High**
- **Location**: `lib/src/runtime/pipeline/zfa_middlewares.dart:17-18` (`intentDigest`); verified against `zorphy_annotation@3.11.7` (`archetype_bases.dart:38-45`, `zorphy_field.dart:77-86`) and generated `example/lib/load_price_intent.zorphy.dart:49-160`.
- **Defective code**:
  ```dart
  String intentDigest(Object? intent) =>
      intent == null ? 'null' : '${intent.toString()}@${intent.hashCode}';
  ```
- **Mechanism & failure**: Generated `@ZorphyIntent` classes implement `ZorphyIntentDigestible` (canonical SHA-256 `intentDigest()`, honoring `@ZorphyField(includeInDigest: false)`) and do **not** override `toString()`. Consequently `intentDigest` reduces every real generated intent to `"Instance of '<Type>'@<32-bit hashCode>"` — vulnerable to 32-bit hash collisions and ignoring `includeInDigest: false` (forcing `example/bin/zuraffa_core_example.dart:2255-2258` to override `digest:` manually).
- **Mask**: `test/unit/pipeline/zfa_middlewares_test.dart:10-20,52-60` uses a hand-written `_Intent` that overrides `toString()` and passes `const _Intent('same')` (canonicalized identical instance), never a real `ZorphyIntentDigestible`.
- **Single-PR fix**: In `intentDigest(Object? intent)`, dispatch `if (intent is ZorphyIntentDigestible) return intent.intentDigest();` before the fallback; add a `ZorphyIntentDigestible` test in `zfa_middlewares_test.dart`.

### 4. `TokenRefreshMiddleware` ignores `ZfaContext` cancellation/deadline and double-rotates tokens on staggered 401s — **High**
- **Location**: `lib/src/runtime/pipeline/zfa_token_refresh.dart:118-137` (`TokenRefreshMiddleware.intercept`).
- **Defective code**:
  ```dart
  final first = await next(input, context);
  switch (first) {
    case Ok<O, AppFailure>(): return first;
    case Err<O, AppFailure>(:final failure):
      if (!isUnauthenticated(failure)) return first;
      final refreshed = await refresher.refresh();
      switch (refreshed) {
        case Err<String, AppFailure>(:final failure): return Err<O, AppFailure>(failure);
        case Ok<String, AppFailure>(:final value): return next(input, withToken(context, value));
      }
  }
  ```
- **Mechanism & failure**:
  1. Never checks `context.abortFailure` before `refresher.refresh()` or before the retry `next(...)`, nor races the wait on `refresh()` against `context.cancellation`/`deadline` — an already-cancelled/expired caller still triggers a network mint and fires a retry.
  2. Never captures `final tokenBefore = refresher.currentToken` before `first`: when request A gets 401 and rotates `t1 -> t2`, and concurrent request B (also sent with `t1`) returns 401 moments later, B unconditionally calls `refresher.refresh()` and rotates `t2 -> t3`, invalidating `t2` on rotating-refresh-token IdPs.
- **Mask**: `test/unit/pipeline/zfa_token_refresh_test.dart:106-272` uses fresh contexts with no cancellation/deadline and only tests simultaneous 401s hitting an in-flight `mint` (`lines 247-271`), never staggered 401s after a completed mint.
- **Single-PR fix**: Check `context.abortFailure` before refresh and retry, race `refresh()` await against `context.cancellation`, and skip `refresh()` (retrying directly with `refresher.currentToken`) when `currentToken != null && currentToken != tokenBefore`.

### 5. `CircuitBreakerMiddleware` does not check `context.abortFailure` before `_admit()`, so a pre-expired `ZfaUseCase` returning `Err(TimeoutFailure)` trips the breaker — **High**
- **Location**: `lib/src/runtime/pipeline/zfa_resilience_middlewares.dart:124-135,199-215` (`CircuitBreakerMiddleware.intercept`, `_recordFailure`), chained with `lib/src/runtime/usecase/zfa_usecase.dart:72-81`.
- **Defective code**:
  ```dart
  final priorFailures = _breaker.failures;
  final probe = _admit();
  if (probe == null) return Err<O, AppFailure>(_openFailure());
  try {
    final result = await next(input, context);
    _record(result);
  ```
- **Mechanism & failure**: `ZfaUseCase.call` catches `ZfaContextAbortedException(TimeoutFailure)` and **returns** `Err(TimeoutFailure)` (`isRetryable: true`). Because `CircuitBreakerMiddleware` never checks `context.abortFailure` before `_admit()`, calling a pipeline with an already-expired context (1) consumes the single `halfOpen` probe slot, and (2) feeds `TimeoutFailure` into `_recordFailure` (`_breaker.failures++`), tripping the breaker **open for all healthy callers** without ever touching the endpoint (not fixed by `#640`, which only handles `CancelledFailure` in `_recordFailure`).
- **Mask**: `test/unit/pipeline/zfa_resilience_middlewares_test.dart:335-425` uses a fake `checkpoint()` that *throws* `ZfaContextAbortedException` instead of a real `ZfaUseCase.call` that returns `Err(TimeoutFailure)`.
- **Single-PR fix**: Check `final abort = context.abortFailure; if (abort != null) return Err<O, AppFailure>(abort);` at the top of `CircuitBreakerMiddleware.intercept` before `_admit()` (and on `Err(TimeoutFailure)` during a run where `context.isExpired()` is true, avoid counting local deadline expiry as an upstream outage). *(Also note as fold-in to `#640`.)*

### 6. `ZfaWireBoundaryProof` feeds raw `Duration`/`Uri` instances bypassing JSON wire decode, and `ZfaProofHarness` counts dual-red / unknown-kind acceptance as killed — **High** (`L16`)
- **Location**: `lib/src/runtime/proof/zfa_wire_boundary_proof.dart:48-73,152-163,199-211`; `lib/src/runtime/proof/zfa_proof_harness.dart:142-158`; verified against `lib/src/runtime/failure/app_failure.zorphy.dart:1049-1056,5701-5709` and `zorphy_annotation@3.11.7` `patch_wire/wire_value.dart:78-80`.
- **Defective code**:
  ```dart
  // zfa_wire_boundary_proof.dart:53, 61, 70
  'retryAfter': const Duration(seconds: 12),
  'requestUri': Uri.parse('https://api.example.test/items'),
  'retryAfter': const Duration(seconds: 30),
  // zfa_wire_boundary_proof.dart:199-211 (_DiscriminatorFlipMutant)
  if (variant == ZfaMutantVariant.mutant) {
    return const <String, Object?>{'ok': true, 'isRetryable': false, 'paths': <String>[], 'actuals': <String>[]};
  }
  return _summarize(AppFailure.fromWire(<String, Object?>{'kind': 'nope'}));
  ```
- **Mechanism & failure**:
  1. `NetworkFailure.toWire` / `RateLimitFailure.toWire` emit `retryAfter` as `int` microseconds and `requestUri` as `String`, but `WB-NET-RETRY-AFTER`, `WB-NET-REQUEST-URI`, and `WB-RATE-RETRY-AFTER` pass live `Duration` and `Uri` objects — hitting the in-process passthrough (`if (value is Duration) return value;`) and **never testing JSON wire decoding**.
  2. `ZfaProofHarness.run` checks only `!zfaDeepEquals(original, mutated)`. In `_TypeCorruptionMutant`, if `fromWire` breaks and rejects both `'m'` and `42` (dual-red), `actuals` differ -> falsely graded **killed**. In `_DiscriminatorFlipMutant`, if `fromWire({'kind': 'nope'})` accepts `'nope'` into `NetworkFailure(isRetryable: true)`, `isRetryable` differs (`true != false`) -> falsely graded **killed**.
- **Mask**: `test/release/proof_suite_certified_test.dart:38-115` works around harness blindness by inspecting `@visibleForTesting debugMutants` directly, while any consumer calling `ZfaProofSuite.certifyAll()` gets false certifications.
- **Single-PR fix**: Replace live `Duration`/`Uri` in `ZfaWireBoundaryProof` with wire primitives (`12000000`, `'https://api.example.test/items'`, `30000000`) matching `toWire()`; assert baseline invariants inside `original` or add an optional baseline predicate to `ZfaSeededMutant` so dual-red / wrong-direction mutations cannot score `killed: true`.

### 7. `ZfaWorldDifferentialGate` counts dual-red `Result.err` as `parity`/`pass`, counts any crash as `stormProof`, and classifies unrehearsed storms as `parity` — **High** (`L16`)
- **Location**: `lib/src/runtime/proof/zfa_world_differential_gate.dart:177-184,210-232`.
- **Defective code**:
  ```dart
  factory ZfaDiffOutcome.of(Object? Function() run) {
    try { return ZfaDiffOutcome._(true, run()); } on Object catch (error) { return ZfaDiffOutcome._(false, error); }
  }
  ...
  if (world.passed && real.passed) {
    outcome = zfaDeepEquals(world.payload, real.payload) ? ZfaDiffClass.parity : ZfaDiffClass.drift;
  } else if (!world.passed && real.passed && behavior.expectWorldRed) {
    outcome = ZfaDiffClass.stormProof;
  }
  ```
- **Mechanism & failure**:
  1. **Typed `Result.err` blindness**: Zuraffa operations return `Result<O, AppFailure>` instead of throwing (`AGENTS.md` rule 4). When both lanes return equal `Err(...)`, `ZfaDiffOutcome.of` marks `passed: true` on both and reports `ZfaDiffClass.parity` + `ZfaDiffVerdict.pass` (**dual-red counted as pass**). When `expectWorldRed: true` and `world` returns a typed `Err(NetworkFailure)`, it is misclassified as unrehearsed.
  2. **Unconstrained `stormProof`**: Any thrown `Object` in `world` (even a `TypeError`/`RangeError` bug before the storm) satisfies `!world.passed && real.passed && expectWorldRed` -> `stormProof` + `pass`.
  3. **Row misclassification**: When `expectWorldRed: true` and both lanes succeed equally, `row.outcome` is set to `ZfaDiffClass.parity` (inflating `report.parity`) even while `verdict` is `drift`.
- **Mask**: `test/unit/proof/zfa_world_differential_gate_test.dart` only passes sync closures returning `int`/`String` or throwing `StateError`, and line 140 explicitly asserts the `ZfaDiffClass.parity` misclassification (`expect(report.rows.single.outcome, ZfaDiffClass.parity)`).
- **Single-PR fix**: Unwrap `Result` in `ZfaDiffOutcome.of` (`Err` -> `passed: false, payload: failure`), add optional `bool Function(Object? error)? expectWorldError` on `ZfaDifferentialBehavior`, and classify `expectWorldRed && world.passed` as `ZfaDiffClass.drift`.

### 8. `ZfaBoundaryFuzzRunner` crashes on throwing `fromWire`, falsely fails nullable `Map` / all-nullable / `@ZorphyField(wireName: ...)` entities — **High** (`L16`)
- **Location**: `lib/src/runtime/proof/zfa_boundary_fuzz_runner.dart:189-203,215-234,262-269`; verified against `zorphy_annotation@3.11.7` `zorphy_field.dart:36-42`, `query/field.dart:4-20`.
- **Defective code**:
  ```dart
  // lines 190, 200 — no try/catch around fromWire
  refused: !_descriptor.fromWire(probe.wire).isOk,
  // line 226 — uses Dart field name, not wireName; line 268 — fallback {}
  static Object? _wrongTypeFor(Object? value) {
    ...
    if (value is Map) return <Object?>[];
    return <String, Object?>{};
  }
  ```
- **Mechanism & failure**:
  1. Despite lines 127–129 promising to catch boundaries that leak a raw `TypeError`, a throwing `fromWire` crashes `run()` uncaught instead of reporting `refused: false`.
  2. When a nullable `Map<String, Object?>?` field is `null` in the seed, `_wrongTypeFor(null)` returns `{}` — which is **valid** for a `Map` field, creating a spurious leak (`passed: false`). Likewise, an entity whose fields are all in `nullableFields` validly accepts `{}` on the unconditional `empty-document` case (line 216).
  3. Keys are addressed by `field.name` (`Field` lacks `jsonKey`), so any `@ZorphyField(wireName: 'snake_case')` field mutates an unknown key instead of the real wire key in tolerant mode (false leaks on 100% of renamed fields).
- **Mask**: `test/unit/proof/zfa_boundary_fuzz_runner_test.dart` only tests 4 hand-written non-throwing doubles (`Product`, `Bundle`, `Note`, `Reading`) with non-null `id`, `String?` (never `Map?`), and zero `wireName` overrides.
- **Single-PR fix**: Wrap `fromWire` calls in `try / on Object` (recording a throw as `refused: false` / rejection), skip `empty-document` when `_nullableFields.length == _descriptor.fields.length`, accept optional `wireNames` map (or read `jsonKey` once `ZorphyField` is exposed on descriptor), and use a non-JSON sentinel / non-Map sentinel for `null` seeds (or probe both `{}` and `[]` and require at least one refusal).

### 9. `ZfaReactionBus._sleepUnlessCancelled` sleeps past `context.deadline` with an uncancellable timer, and `policy.backoff` throws escape `_runNow` — **Medium**
- **Location**: `lib/src/runtime/pipeline/zfa_reaction_bus_cascade.dart:70,315-329`.
- **Defective code**:
  ```dart
  await _sleepUnlessCancelled(currentContext, policy.delayFor(attempts));
  ...
  await Future.any<void>(<Future<void>>[
    context.clock.sleep(delay),
    abort.future,
  ]);
  ```
- **Mechanism & failure**: Unlike sibling `RetryMiddleware` (`zfa_middlewares.dart:145-150`), `_sleepUnlessCancelled` ignores `context.deadline` (sleeping a 5-minute backoff past a 1-second deadline, and advancing `ZfaVirtualClock` past the deadline) and uses uncancellable `clock.sleep` instead of `clock.createTimer` (`zfa_clock.dart:26`). Also `policy.delayFor(attempts)` is outside `_guard(...)`, so a throwing `backoff` escapes `ZfaReactionBus.run` uncaught.
- **Mask**: `test/unit/pipeline/zfa_reaction_bus_test.dart:510-544` tests cancellation during backoff with no `deadline` and a non-throwing `_fiveMinutes` backoff.
- **Single-PR fix**: Wrap `policy.delayFor(attempts)` in `_guard`, cap `delay` to `deadline.difference(context.clock.now)` (returning immediately if `<= Duration.zero`), and wait using `context.clock.createTimer` cancelled in `finally`. *(Coordinate with `#638`.)*

### 10. `ZfaReactionBus` dead-letters caller-cancelled hops (`CancelledFailure`) and lets cancelled runs consume/evict `maxBufferedRuns` slots — **Medium**
- **Location**: `lib/src/runtime/pipeline/zfa_reaction_bus_cascade.dart:93-114`; `lib/src/runtime/pipeline/zfa_reaction_bus.dart:276-295`.
- **Defective code**:
  ```dart
  // zfa_reaction_bus_cascade.dart:93
  if (deadLetter != null) {
    await deadLetter.write(ZfaReactionDeadLetterEntry(...));
  }
  // zfa_reaction_bus.dart:285-294
  if (_buffer.length + 1 > maxBufferedRuns) {
    _buffer.removeFirst().discard(code: 'reaction.bufferOverflow', ...);
  }
  _buffer.add(buffered);
  ```
- **Mechanism & failure**:
  1. Any non-`Ok` hop — including `CancelledFailure` (user explicitly cancelled) — is written to `deadLetter` and replayed on the next `ZfaSupervisor.recover`, resurrecting cancelled operations.
  2. When paused, `run()` buffers even already-cancelled/expired contexts without checking `context.abortFailure` (evicting live queued runs on overflow) and never removes a buffered entry if cancelled while paused.
- **Mask**: `test/unit/pipeline/zfa_reaction_bus_test.dart:565-645,700-960` only dead-letters `AppFailure.storage` and never passes a cancelled context while paused.
- **Single-PR fix**: Skip `deadLetter.write` when `failure is CancelledFailure`; in `ZfaReactionBus.run` when paused, return `Ok(ZfaReactionRun(fired: const [], failure: abort))` immediately if `context.abortFailure != null` and attach a cancel listener to drop/complete buffered entries on cancellation.

### 11. Concurrent `ZfaReactionBus.drainAndClose` with a shorter timeout prematurely discards buffered runs for an earlier caller — **Medium**
- **Location**: `lib/src/runtime/pipeline/zfa_reaction_bus.dart:210-235` (`ZfaReactionBus.drainAndClose`).
- **Defective code**:
  ```dart
  final outcome = await zfaAwaitDrain(
    pending.isEmpty ? null : Future.wait(pending),
    timeout,
  );
  if (outcome == ZfaDrainOutcome.timedOut) clearBuffer();
  return outcome;
  ```
- **Mechanism & failure**: Calling `drainAndClose(10s)` followed concurrently by `drainAndClose(10ms)` shares `_drainDone`, lets the second call time out at 10ms and invoke `clearBuffer()` (discarding all queued runs with `reaction.bufferCleared`), causing the first caller (still within its 10s budget) to observe `_drainDone` complete early and falsely report `ZfaDrainOutcome.drained`.
- **Mask**: `test/unit/pipeline/zfa_reaction_bus_test.dart:1029-1193` never invokes `drainAndClose` concurrently or twice.
- **Single-PR fix**: Memoize the first active shutdown future (or guard `clearBuffer()` so only a single shutdown owner executes teardown).

### 12. Low / Hygiene Bundle (Proof & Signal Leak Detector) — **Low**
- **`test/unit/proof/zfa_signal_leak_detector_test.dart:61-74`**: `if (!collected) markTestSkipped(...)` sits **after** `expect(report.retained, isEmpty)`, causing a GC hiccup to fail red instead of skipping (contradicting lines 124–127 of the same file).
- **`lib/src/runtime/proof/zfa_signal_leak_detector.dart:81`**: `watch(node)` appends duplicate `WeakReference`s for the same node, inflating `watchedCount`/`retained`, while `unwatch(node)` removes all copies and shifts every subsequent index.
- **`test/unit/signals/signal_leak_detector_test.dart:31-49`**: Duplicates a local `class SignalLeakDetector` instead of exercising production `ZfaSignalLeakDetector` (`L6`).
- **`lib/src/runtime/proof/zfa_proof.dart:4-6`**: Doc comment claims `ZfaVirtualClock` ("the virtual clock") is test-only in `lib/testing.dart`, contradicting `lib/runtime.dart:25` (`issue #421`).

---

## 3. Fold-ins to Existing Open Issues

- **Fold-in to `#637` (`RetryMiddleware`)**: `lib/src/runtime/pipeline/zfa_middlewares.dart:100` (`if (jitter < 0 || jitter > 1)`) misses `double.nan` (IEEE-754 comparisons both `false`), which passes construction and throws uncaught `UnsupportedError: NaN` in `micros.round()` at line 177 on first retry (mask: `zfa_middlewares_test.dart:123-135` only tests `jitter: 2`). Change guard to `if (!jitter.isFinite || jitter < 0 || jitter > 1)`.
- **Fold-in to `#640` (`CircuitBreakerMiddleware` + `RateLimitMiddleware`)**: See Gap 5 above — `#640`'s planned `_recordFailure` check only catches `CancelledFailure` during a half-open probe; adding `final abort = context.abortFailure; if (abort != null) return Err<O, AppFailure>(abort);` before `_admit()` (matching `#640`'s own `RateLimitMiddleware` fix) also stops pre-expired `ZfaUseCase` `Err(TimeoutFailure)` returns from poisoning the breaker. Mask: `zfa_resilience_middlewares_test.dart:335-425` throws `ZfaContextAbortedException` instead of returning `Err`.
- **Fold-in to `#638` (`ZfaReactionBus` retry backoff)**: See Gap 9 above — `#638` checks `currentContext.abortFailure` after `_sleepUnlessCancelled`, but `_sleepUnlessCancelled` still sleeps past `context.deadline` without clamping or using `createTimer`.
- **Fold-in to `#629` (`DedupeMiddleware`)**: `lib/src/runtime/pipeline/zfa_middlewares.dart:285-287` does not check `context.abortFailure` before returning `_inFlight[key]`, so an already-cancelled/expired/over-budget caller bypasses cancellation and receives another caller's `Ok`. (Also confirms `#629`'s out-of-scope note on caller-A cancellation poisoning live caller-B remains an open follow-up.)
- **Fold-in to `#624` (`CancellationToken.detach()`)**: Once `#624` lands, `ZfaReactionBus._childContext` (`zfa_reaction_bus_cascade.dart:296-303`) should detach hop child tokens when the run completes (currently leaked on long-lived root contexts as noted in `#624`).

---

## 4. Refutation Ledger

| ID | Hypothesis | Verdict | Evidence |
| --- | --- | --- | --- |
| H1 | `ZfaPipeline.run` leaks raw throws vs `ZfaUseCase` contract | **VERIFIED** | `zfa_middleware.dart:97-107` lacks `on Object`; `zfa_usecase.dart:61-64` delegates to pipeline; `zfa_middleware_test.dart:260-276` masks it |
| H2 | `TelemetryMiddleware` drops `'error'` & span on thrown aborts/failures | **VERIFIED** | `zfa_middlewares.dart:234-252` has no `try/catch`; `telemetry_wiring_test.dart` never throws |
| H3 | `intentDigest` ignores `ZorphyIntentDigestible.intentDigest()` | **VERIFIED** | `zfa_middlewares.dart:17-18` vs `zorphy_annotation@3.11.7` `archetype_bases.dart:38-45` & `example/lib/load_price_intent.zorphy.dart:49-160` |
| H4 | `RetryMiddleware` accepts `jitter: double.nan` -> `UnsupportedError` | **VERIFIED** | `zfa_middlewares.dart:100,177` (fold-in to `#637`) |
| H5 | `TokenRefreshMiddleware` ignores abort/deadline & double-rotates stale 401s | **VERIFIED** | `zfa_token_refresh.dart:118-137`; `zfa_token_refresh_test.dart:106-272` masks both |
| H6 | `CircuitBreakerMiddleware` admits pre-expired contexts -> `TimeoutFailure` trips breaker | **VERIFIED** | `zfa_resilience_middlewares.dart:124-135,209-215` + `zfa_usecase.dart:72-81` (Gap 5 / fold-in to `#640`) |
| H7 | `DedupeMiddleware` leaks `_inFlight` entry on sync throw from `next` | **DISPROVED** | `zfa_middlewares.dart:288-289`: `next()` runs before `_inFlight[key] = future` |
| H8 | `DedupeMiddleware` lets done callers join `_inFlight` & shares cancel failure | **VERIFIED** | `zfa_middlewares.dart:285-296` (fold-in to `#629`) |
| H9 | `RateLimitMiddleware.availableTokens` breaks on backward NTP step | **DISPROVED** | `zfa_resilience_middlewares.dart:457-458,494-497`: negative `elapsed < _refillMicros` returns `_bucket.tokens`; `_refill` rebases |
| H10 | `BulkheadMiddleware` leaks slots/timers/listeners on abort/hand-off race | **DISPROVED** | `zfa_resilience_middlewares.dart:301-387`: atomic `waiting.remove` + `finally` cleanup |
| H11 | `ZfaReactionBus._sleepUnlessCancelled` sleeps past deadline & unguarded `backoff` | **VERIFIED** | `zfa_reaction_bus_cascade.dart:70,315-329` (Gap 9 / fold-in to `#638`) |
| H12 | `ZfaReactionBus` dead-letters `CancelledFailure` & buffers done contexts | **VERIFIED** | `zfa_reaction_bus_cascade.dart:93-114`, `zfa_reaction_bus.dart:276-295` (Gap 10) |
| H13 | `ZfaReactionBus` deferred `ArgumentError` when paused without `intentCodec` | **DISPROVED** | Explicitly pinned contract in `zfa_reaction_bus_test.dart:913-931` |
| H14 | Concurrent `ZfaReactionBus.drainAndClose` with shorter timeout clears live drain | **VERIFIED** | `zfa_reaction_bus.dart:210-235` (Gap 11) |
| H15 | `ZfaWireBoundaryProof` bypasses JSON wire decode (`Duration`/`Uri`) & false kills | **VERIFIED** | `zfa_wire_boundary_proof.dart:53,61,70,152-163,199-211`; `app_failure.zorphy.dart:1049-1056,5701-5709`; `patch_wire/wire_value.dart:78-80` |
| H16 | `ZfaWorldDifferentialGate` counts dual-red `Result.err` as `parity`/`pass` & any throw as `stormProof` | **VERIFIED** | `zfa_world_differential_gate.dart:177-184,210-232`; `zfa_world_differential_gate_test.dart:140` asserts the parity bug |
| H17 | `ZfaBoundaryFuzzRunner` crashes on throwing `fromWire`; false leaks on nullable `Map`/all-nullable/`wireName` | **VERIFIED** | `zfa_boundary_fuzz_runner.dart:190,200,215-234,262-269`; `zorphy_field.dart:36-42`, `query/field.dart:4-20` |
| H18 | `ZfaSignalLeakDetector` duplicate `watch`, inverted test skip, duplicated test class, stale doc | **VERIFIED** | `zfa_signal_leak_detector.dart:81`, `zfa_signal_leak_detector_test.dart:61-74`, `signal_leak_detector_test.dart:31-49`, `zfa_proof.dart:4-6` |
| H19 | Local gate execution (`dart analyze`/`dart test`), `gh run list`, external consumer repos | **UNVERIFIABLE** | Sandbox blocks writes to `/usr/local/share/flutter/bin/cache`, `~/.dart-tool`, `~/.dartServer` and reads of `~/.config/gh/config.yml` and `~/Developer/` outside workspace |

---

## 5. Not Verified

- **Live gate execution**: `dart analyze --fatal-infos`, `dart test`, `dart format`, and `tool/check_invariants.dart` could not execute in this read-only sandbox (`Operation not permitted` on `/usr/local/share/flutter/bin/cache/engine.stamp.tmp.*`, `~/.dart-tool`, `~/.dartServer`).
- **Hosted CI status**: `gh run list` could not read `~/.config/gh/config.yml` (`Operation not permitted`).
- **Downstream consumer repos**: `~/Developer/` outside `zuraffa_core` is inaccessible (`Operation not permitted`), so external callers of `ZfaPipeline`, `ZfaReactionBus`, and `testing.dart` proof harnesses could not be enumerated (in-repo consumers checked: `lib/src/di/`, `lib/src/testing/zfa_incident_replay.dart`, `example/`).
- **Working tree**: `git status --short` clean; zero tracked or scratch files modified.
