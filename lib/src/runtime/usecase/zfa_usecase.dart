import 'dart:async';
import 'dart:collection';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// A `@ZorphyIntent` archetype that declares its own replay contract.
///
/// zorphy emits `bool get replaySafe` on every generated intent leaf, carrying
/// the archetype's `@ZorphyIntent(replaySafe: …)` decision — the annotation is
/// compile-time, so that getter is the only runtime form of it. This interface
/// NAMES the getter, so a hand-written intent can state the contract nominally.
///
/// It exists so replay safety is READ from the intent, never passed beside it
/// (zuraffa_core#154): the supervisor journals the decision
/// [replaySafeOf] reads, so no call-site flag can widen an archetype that says
/// `replaySafe: false` into a replay after a crash.
///
/// Both a hand-written intent and a generated `@ZorphyIntent` leaf can state
/// the contract by implementing this interface: since arrrrny/zorphy#864 the
/// emitter carries a `$` declaration's `implements` clause onto the generated
/// class.
abstract interface class ZfaReplayDeclaringIntent implements ZorphyIntentBase {
  /// Whether replaying this intent after a crash is side-effect-safe.
  bool get replaySafe;

  /// The replay decision [intent] declares, or `false` — the crash-fence
  /// default — when it declares none.
  ///
  /// The read is nominal: a generated intent opts in by writing
  /// `implements ZfaReplayDeclaringIntent` on its `$` declaration, and the
  /// emitter carries that clause onto the generated class
  /// (arrrrny/zorphy#864). An intent that does not implement the interface
  /// declares no contract this kernel can read, so it is journaled
  /// `replaySafe: false` and is never replayed.
  static bool replaySafeOf(ZorphyIntentBase intent) =>
      intent is ZfaReplayDeclaringIntent && intent.replaySafe;
}

/// The async request/response use case (ZFC-006).
///
/// A use case is the kernel's single entry point for one unit of application
/// behaviour: it takes one [intent] and the ambient [ZfaContext], and returns
/// the operation's value. The context is always the **last** parameter — the
/// intent is the subject, the context is the ambient scope — so every call
/// site reads `(intent, ctx)`.
///
/// [call] is the fixed template: it runs the cooperative cancellation
/// checkpoint ([ZfaContext.throwIfCancelled]) **before** any work, then
/// delegates to [execute]. Subclasses implement [execute] only and inherit
/// cancellation handling, so a cancelled context never runs the operation
/// body (AGENTS.md rule 4 — typed failures only).
///
/// [call] **returns a [Result] and never throws the typed abort**
/// (zuraffa_core#73): a cancelled, expired or over-budget context — and a
/// typed [AppFailure] raised inside [execute] — surface as an `Err`, so every
/// caller gets the no-uncaught-throw guarantee without hand-rolling a
/// try/catch. A RAW error escaping [execute] is deliberately NOT converted
/// here: normalization is the boundary's job ([ZfaController.dispatch], the
/// pipeline), so a stray `StateError` stays observable until that boundary.
///
/// [I] is bounded by [ZorphyIntentBase] so only a real intent — a command with
/// replay semantics — can drive a use case.
abstract base class ZfaUseCase<I extends ZorphyIntentBase, O> {
  const ZfaUseCase();

  /// Runs [execute] against a live context and returns `Ok(value)`, or `Err`
  /// carrying the typed abort (cancellation / deadline / budget) — or any
  /// typed [AppFailure] [execute] raises — without throwing.
  Future<Result<O, AppFailure>> call(I intent, ZfaContext ctx) async {
    try {
      ctx.throwIfCancelled();
      return Result<O, AppFailure>.ok(await execute(intent, ctx));
    } on ZfaContextAbortedException catch (aborted) {
      return Result<O, AppFailure>.err(aborted.failure);
    } on AppFailure catch (failure) {
      return Result<O, AppFailure>.err(failure);
    }
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  Future<O> execute(I intent, ZfaContext ctx);
}

/// The synchronous request/response use case (ZFC-006).
///
/// The synchronous sibling of [ZfaUseCase]: [call] returns [O] directly, with
/// the same context-last signature and the same cooperative cancellation
/// checkpoint before [execute] runs.
abstract base class ZfaSyncUseCase<I extends ZorphyIntentBase, O> {
  const ZfaSyncUseCase();

  /// Runs [execute] against a live context, or throws the typed abort
  /// ([ZfaContextAbortedException], wrapping the failure) when the context is
  /// already done.
  ///
  /// The sync sibling keeps the throwing contract (zuraffa_core#73): there is
  /// no `Future` to carry an `Err`, so a [Result] here would force every sync
  /// caller to unwrap. Callers that prefer a [Result] wrap at their boundary.
  O call(I intent, ZfaContext ctx) {
    ctx.throwIfCancelled();
    return execute(intent, ctx);
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  O execute(I intent, ZfaContext ctx);
}

/// The streaming use case (ZFC-006).
///
/// The multi-value sibling of [ZfaUseCase]: [call] returns a [Stream] of [O]
/// over a lazy controller. The cooperative cancellation checkpoint runs when
/// the stream is listened to, before the source is produced, and **again
/// before every emission**, so a context cancelled (or a deadline passed /
/// budget exhausted) after [call] returns is observed mid-stream and surfaces
/// as an unwrapped [AppFailure] on the stream's `onError` rather than letting
/// the stream keep emitting. A cancellation listener on the context aborts an
/// idle stream too (one with no emission to check), so cancellation never
/// waits for the source's next event. This keeps the streaming sibling
/// symmetric with the async/sync/background ones, which all run under one
/// checkpoint.
///
/// The abort never escapes [call] as a throw (zuraffa_core#293): a pre-start
/// abort answers an error stream, and a mid-stream abort emits the failure and
/// closes the stream, so `await for` terminates instead of hanging. Every
/// termination path is idempotent (zuraffa_core#298): a concurrent cancel and
/// backpressure overflow (or upstream done) emits exactly one failure and
/// closes the controller once. The upstream cancel is initiated before the
/// downstream controller closes, but its completion is never awaited ahead of
/// the consumer (a source slow to cancel must not keep the failure from being
/// delivered), and the context cancellation listener is detached on every
/// exit, so a long-lived parent context never accumulates listeners from
/// short-lived streams. A synchronous throw from [execute] that is not an
/// abort terminates the stream too instead of escaping into the zone.
///
/// [backpressure] bounds what [call] may buffer while the consumer cannot keep
/// up. Without one the stream hands every emission straight to the consumer
/// (Dart buffers paused subscriptions without bound); with one, the policy's
/// decision — drop the oldest, drop the latest, or fail — applies to the
/// emissions that arrive while the consumer is paused (issue #40).
abstract base class ZfaStreamUseCase<I extends ZorphyIntentBase, O> {
  const ZfaStreamUseCase();

  /// Runs [execute] against a live context, re-checking the context before each
  /// emission and on cancellation, or delivers the typed abort ([AppFailure])
  /// as a stream error when the context is done.
  ///
  /// A pre-start abort — or one raised synchronously by [execute] — answers an
  /// error stream instead of throwing out of [call]. A mid-stream abort emits
  /// the failure on `onError` and immediately closes the stream, so an
  /// `await for` loop terminates cleanly.
  ///
  /// [backpressure], when given, bounds the emissions buffered while the
  /// consumer is paused; the per-emission cancellation checkpoint still runs
  /// over every delivered value.
  Stream<O> call(
    I intent,
    ZfaContext ctx, {
    StreamBackpressurePolicy? backpressure,
  }) {
    late final StreamController<O> controller;
    StreamSubscription<O>? upstreamSub;
    void Function()? detachCancelListener;
    var terminated = false;

    // The single exit for every failure path: the cancellation listener, the
    // per-emission checkpoint, an upstream error and the backpressure policy
    // all funnel here, and the `terminated` guard makes it idempotent, so a
    // double-close race (concurrent cancel + overflow / done) emits exactly
    // one failure and closes the controller once.
    Future<void> terminateWithError(AppFailure failure) async {
      if (terminated) return;
      terminated = true;
      detachCancelListener?.call();
      // The upstream cancel is INITIATED before the downstream controller
      // closes, so the source is never left running behind a closed stream.
      // Its completion is awaited only afterwards: a source parked in an
      // await (or a controller whose onCancel awaits I/O) must not keep the
      // failure from reaching the consumer or the stream from closing.
      final pendingCancel = upstreamSub?.cancel();
      if (!controller.isClosed) {
        controller.addError(failure);
        await controller.close();
      }
      await pendingCancel;
    }

    void terminateCleanly() {
      if (terminated) return;
      terminated = true;
      detachCancelListener?.call();
      unawaited(controller.close());
    }

    void handleData(O value) {
      if (terminated) return;
      try {
        ctx.throwIfCancelled();
      } on ZfaContextAbortedException catch (aborted) {
        unawaited(terminateWithError(aborted.failure));
        return;
      }
      controller.add(value);
    }

    void handleError(Object error, StackTrace stackTrace) {
      final failure = switch (error) {
        ZfaContextAbortedException(:final failure) => failure,
        _ => AppFailure.from(error, stackTrace),
      };
      unawaited(terminateWithError(failure));
    }

    void handleContextCancelled() {
      try {
        ctx.throwIfCancelled();
      } on ZfaContextAbortedException catch (aborted) {
        unawaited(terminateWithError(aborted.failure));
      }
    }

    controller = StreamController<O>(
      onListen: () {
        // Lazy: the abort is observed when the consumer listens, never as a
        // synchronous throw out of call().
        try {
          ctx.throwIfCancelled();
        } on ZfaContextAbortedException catch (aborted) {
          unawaited(terminateWithError(aborted.failure));
          return;
        }
        detachCancelListener = ctx.cancellation.addCancelListener(
          handleContextCancelled,
        );
        try {
          final source = execute(intent, ctx);
          final bounded = backpressure == null
              ? source
              : backpressure.pipe(source);
          upstreamSub = bounded.listen(
            handleData,
            onError: handleError,
            onDone: terminateCleanly,
          );
          // A context cancelled synchronously inside execute() terminates
          // while `upstreamSub` is still null; the subscription created just
          // after must be cancelled too, or the source runs on forever
          // behind a closed stream.
          if (terminated) {
            unawaited(upstreamSub?.cancel());
          }
        } on ZfaContextAbortedException catch (aborted) {
          unawaited(terminateWithError(aborted.failure));
        } on Object catch (error, stackTrace) {
          // Any other synchronous throw (a source factory's StateError, a
          // TypeError in execute, a bad backpressure pipe) must terminate the
          // stream: a throw escaping onListen reaches the zone's uncaught
          // handler, so the consumer would receive neither an error nor done,
          // and the cancellation listener would never detach.
          unawaited(terminateWithError(AppFailure.from(error, stackTrace)));
        }
      },
      onPause: () => upstreamSub?.pause(),
      onResume: () => upstreamSub?.resume(),
      onCancel: () {
        // The consumer took the stream: every later termination path is a
        // no-op, and the upstream cancel is guarded so a failing source
        // cancel cannot surface as an unhandled async error (zuraffa_core#693).
        terminated = true;
        detachCancelListener?.call();
        unawaited(_cancelQuietly(upstreamSub));
      },
    );
    return controller.stream;
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  Stream<O> execute(I intent, ZfaContext ctx);
}

/// The awaited, value-discarding use case (ZFC-006).
///
/// The background sibling of [ZfaUseCase]: [call] is `async` and **awaits**
/// [execute] to completion, then discards its value — the returned
/// `Future<Result<void, AppFailure>>` does not complete until the work
/// finishes, so the caller cannot actually forget it (it is *awaited, value
/// discarded*, not detached). The cooperative cancellation checkpoint still
/// runs first, so a cancelled context never starts the background work and
/// [execute] is left untouched.
///
/// This is an **in-process** execution shape only: it runs inside the live
/// Dart isolate while the app process exists, and it is not an OS
/// terminated-app scheduler. For periodic or deferred wakeups that survive
/// the OS suspending or terminating the app (Android `WorkManager`, iOS
/// `BGAppRefreshTask`/`BGProcessingTask`, macOS
/// `NSBackgroundActivityScheduler`), implement `ZfaBackgroundSchedulerPort`
/// from `zuraffa_core/durable.dart`, whose `ZfaBackgroundRunOutcome` carries
/// the two-tier checkpoint semantics for the closed-app case.
abstract base class ZfaBackgroundUseCase<I extends ZorphyIntentBase, O> {
  const ZfaBackgroundUseCase();

  /// Runs [execute] against a live context to completion, discarding its
  /// value, and answers `Ok(null)`.
  ///
  /// A pre-start abort, an abort thrown inside [execute], or a typed
  /// [AppFailure] raised by [execute] answers `Err(failure)` instead of
  /// throwing (zuraffa_core#293), matching [ZfaUseCase.call]'s no-uncaught-
  /// typed-failure guarantee.
  Future<Result<void, AppFailure>> call(I intent, ZfaContext ctx) async {
    try {
      ctx.throwIfCancelled();
      await execute(intent, ctx);
    } on ZfaContextAbortedException catch (aborted) {
      return Err<void, AppFailure>(aborted.failure);
    } on AppFailure catch (failure) {
      return Err<void, AppFailure>(failure);
    }
    return const Ok<void, AppFailure>(null);
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  Future<O> execute(I intent, ZfaContext ctx);
}

/// The decision a [ZfaStreamUseCase] (or a [ZfaLink]) makes when the consumer
/// cannot keep up and the bounded buffer is full (issue #40).
///
/// Dart's paused subscriptions buffer without bound: a slow consumer behind a
/// fast producer grows memory without limit. This policy closes that hole with
/// an explicit, bounded queue and a declared decision for the emission that
/// arrives when the queue is already full:
///
/// - [StreamBackpressurePolicy.dropOldest] — evict the OLDEST buffered
///   emission to make room. The consumer catches up on the newest values; the
///   stale ones are gone.
/// - [StreamBackpressurePolicy.dropLatest] — drop the arriving emission
///   instead. The consumer keeps the head of the stream and loses the tail.
/// - [StreamBackpressurePolicy.failOnOverflow] — fail the stream with the
///   typed `AppFailure.interrupted` (code `stream.backpressure.overflow`)
///   rather than lose data silently. Values accepted before the overflow still
///   deliver, in acceptance order, ahead of the failure.
///
/// [pipe] is the single mechanism all three decisions share: it bridges the
/// consumer's pause into an explicitly bounded buffer, so the decision — never
/// an unbounded queue — is what a slowdown produces.
sealed class StreamBackpressurePolicy {
  const StreamBackpressurePolicy(this.capacity);

  /// The number of emissions the policy may hold while the consumer is
  /// paused. Must be at least 1: a zero-capacity policy could never deliver
  /// an accepted value.
  final int capacity;

  /// Binds this policy to [source], producing a stream whose buffering is
  /// bounded by [capacity] and whose overflow follows the policy's decision.
  ///
  /// Failures ([onError]) are never buffered or dropped — a failure is not a
  /// data point to shed — they are forwarded as they arrive.
  ///
  /// A consumer cancel terminates the pipe: buffered emissions and a queued
  /// overflow failure are dropped, and the upstream is cancelled through
  /// [_cancelQuietly], so a failing upstream cancel cannot surface as an
  /// unhandled async error (zuraffa_core#693). Every emission, error and done
  /// is guarded by `terminated`/`isClosed` so a late delivery after the cancel
  /// cannot reach the closed controller.
  Stream<T> pipe<T>(Stream<T> source) {
    final buffer = ListQueue<T>();
    var sourceDone = false;
    AppFailure? pendingFailure;
    var paused = false;
    var terminated = false;
    StreamController<T>? out;
    StreamSubscription<T>? sub;

    void drain() {
      if (out == null || out.isClosed || terminated) return;
      while (buffer.isNotEmpty && !paused && !terminated) {
        out.add(buffer.removeFirst());
      }
      if (paused || terminated) return;
      if (pendingFailure != null) {
        final failure = pendingFailure!;
        pendingFailure = null;
        if (out.isClosed || terminated) return;
        out.addError(failure);
        unawaited(out.close());
        return;
      }
      if (sourceDone && !out.isClosed && !terminated) {
        unawaited(out.close());
      }
    }

    out = StreamController<T>(
      onPause: () => paused = true,
      onResume: () {
        paused = false;
        drain();
      },
      // A cancelled consumer abandons the pipe: cancel the upstream
      // subscription (Dart's paused-subscription buffering would otherwise
      // keep the source alive and its emissions buffered forever) and drop
      // everything held for it. `terminated` short-circuits any racing
      // onDone/drain so the closing controller never receives another add or
      // a second close (zuraffa_core#693).
      onCancel: () {
        terminated = true;
        buffer.clear();
        pendingFailure = null;
        return _cancelQuietly(sub);
      },
      onListen: () {
        sub = source.listen(
          (T value) {
            if (terminated) return;
            if (out == null || out.isClosed) return;
            if (paused) {
              if (buffer.length < capacity) {
                buffer.add(value);
                return;
              }
              switch (this) {
                case _DropOldestBackpressure():
                  buffer
                    ..removeFirst()
                    ..add(value);
                case _DropLatestBackpressure():
                  break;
                case _FailOnOverflowBackpressure():
                  unawaited(_cancelQuietly(sub));
                  pendingFailure = AppFailure.interrupted(
                    message:
                        'the stream overflowed its backpressure capacity '
                        '($capacity)',
                    code: 'stream.backpressure.overflow',
                  );
              }
              return;
            }
            out.add(value);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (terminated) return;
            if (out == null || out.isClosed) return;
            out.addError(error, stackTrace);
          },
          onDone: () {
            sourceDone = true;
            drain();
          },
        );
      },
    );
    return out.stream;
  }

  /// Keeps the newest [capacity] buffered emissions, evicting the oldest one
  /// on every overflow.
  factory StreamBackpressurePolicy.dropOldest({required int capacity}) {
    _validateBackpressureCapacity(capacity);
    return _DropOldestBackpressure(capacity);
  }

  /// Keeps the oldest [capacity] buffered emissions, dropping every emission
  /// that arrives on overflow.
  factory StreamBackpressurePolicy.dropLatest({required int capacity}) {
    _validateBackpressureCapacity(capacity);
    return _DropLatestBackpressure(capacity);
  }

  /// Fails the stream with the typed interrupted failure on the first
  /// overflow instead of losing an emission.
  factory StreamBackpressurePolicy.failOnOverflow({required int capacity}) {
    _validateBackpressureCapacity(capacity);
    return _FailOnOverflowBackpressure(capacity);
  }
}

void _validateBackpressureCapacity(int capacity) {
  if (capacity < 1) {
    throw ArgumentError.value(
      capacity,
      'capacity',
      'must be at least 1: a zero+capacity policy could never deliver '
          'an accepted value',
    );
  }
}

final class _DropOldestBackpressure extends StreamBackpressurePolicy {
  const _DropOldestBackpressure(super.capacity);
}

final class _DropLatestBackpressure extends StreamBackpressurePolicy {
  const _DropLatestBackpressure(super.capacity);
}

final class _FailOnOverflowBackpressure extends StreamBackpressurePolicy {
  const _FailOnOverflowBackpressure(super.capacity);
}

/// Cancels [subscription] without letting a failing cancel surface as an
/// unhandled async error. Used on every cancellation path that does not await
/// the upstream (zuraffa_core#693): the stream is terminating either way, and
/// a failing cancel must not wedge it or crash the zone.
Future<void> _cancelQuietly<T>(StreamSubscription<T>? subscription) async {
  try {
    await subscription?.cancel();
  } on Object {
    // Swallowed on purpose: the stream is terminating either way, and a
    // failing cancel must not propagate into the zone (zuraffa_core#693).
  }
}
