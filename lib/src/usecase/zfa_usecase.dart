import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../context/zfa_context.dart';
import '../stream/stream_backpressure.dart';

/// The async request/response use case (ZFC-006).
///
/// A use case is the kernel's single entry point for one unit of application
/// behaviour: it takes one [intent] and the ambient [ZfaContext], and returns
/// the operation's value. The context is always the **last** parameter — the
/// intent is the subject, the context is the ambient scope — so every call
/// site reads `(intent, ctx)`.
///
/// [call] is the fixed template: it runs the cooperative cancellation
/// checkpoint ([ZfaContext.throwIfDone]) **before** any work, then delegates
/// to [execute]. Subclasses implement [execute] only and inherit cancellation
/// handling, so a cancelled context unwinds with a typed [AppFailure] and
/// never runs the operation body (AGENTS.md rule 4 — typed failures only).
///
/// [I] is bounded by [ZorphyIntentBase] so only a real intent — a command with
/// replay semantics — can drive a use case.
abstract base class ZfaUseCase<I extends ZorphyIntentBase, O> {
  const ZfaUseCase();

  /// Runs [execute] against a live context, or throws the typed cancellation /
  /// deadline / budget failure when the context is already done.
  Future<O> call(I intent, ZfaContext ctx) {
    ctx.throwIfDone();
    return execute(intent, ctx);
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

  /// Runs [execute] against a live context, or throws the typed failure when
  /// the context is already done.
  O call(I intent, ZfaContext ctx) {
    ctx.throwIfDone();
    return execute(intent, ctx);
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  O execute(I intent, ZfaContext ctx);
}

/// The streaming use case (ZFC-006).
///
/// The multi-value sibling of [ZfaUseCase]: [call] returns a [Stream] of [O].
/// The cooperative cancellation checkpoint runs when [call] is invoked, before
/// the stream is produced, and **again before every emission**, so a context
/// cancelled (or a deadline passed / budget exhausted) after [call] returns is
/// observed mid-stream and unwinds with the typed [AppFailure] rather than
/// letting the stream keep emitting. This keeps the streaming sibling symmetric
/// with the async/sync/background ones, which all run under one checkpoint.
///
/// A [backpressure] policy bounds a fast producer: the stream buffers up to
/// [StreamBackpressurePolicy.capacity] values, then drops oldest / drops latest
/// / fails with a typed [AppFailure] on overflow (ZFC-006). With no policy the
/// stream is unbounded, exactly as before.
///
/// The bound is on **buffered count, not consumer lag**: a drop policy emits
/// nothing until the source completes, and fail-on-overflow trips once the
/// source has produced more than [StreamBackpressurePolicy.capacity] values in
/// total, regardless of how fast the consumer drains. Callers expecting
/// pause-based backpressure (a slow consumer holding the producer) should not
/// rely on this bound.
abstract base class ZfaStreamUseCase<I extends ZorphyIntentBase, O> {
  const ZfaStreamUseCase();

  /// Runs [execute] against a live context, re-checking the context before each
  /// emission, or throws the typed failure when the context is already done.
  ///
  /// When [backpressure] is given, a producer faster than the consumer is
  /// bounded by the policy rather than buffering without bound.
  Stream<O> call(
    I intent,
    ZfaContext ctx, {
    StreamBackpressurePolicy? backpressure,
  }) {
    ctx.throwIfDone();
    final source = execute(intent, ctx);
    if (backpressure == null) {
      return source.transform(
        StreamTransformer<O, O>.fromHandlers(
          handleData: (O value, EventSink<O> sink) {
            ctx.throwIfDone();
            sink.add(value);
          },
        ),
      );
    }
    return _applyBackpressure(source, ctx, backpressure);
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  Stream<O> execute(I intent, ZfaContext ctx);

  Stream<O> _applyBackpressure(
    Stream<O> source,
    ZfaContext ctx,
    StreamBackpressurePolicy policy,
  ) {
    final buffer = ZfaBackpressureBuffer<O>(policy);
    late StreamController<O> controller;
    StreamSubscription<O>? subscription;
    controller = StreamController<O>(
      onListen: () {
        subscription = source.listen(
          (O value) {
            ctx.throwIfDone();
            buffer.add(value);
            if (buffer.overflowed) {
              zfaFailOverflow(controller);
              subscription?.cancel();
            }
          },
          onError: controller.addError,
          onDone: () {
            for (final O value in buffer.drain()) {
              controller.add(value);
            }
            controller.close();
          },
        );
      },
      onCancel: () => subscription?.cancel() ?? Future<void>.value(),
    );
    return controller.stream;
  }
}

/// The awaited, value-discarding use case (ZFC-006).
///
/// The background sibling of [ZfaUseCase]: [call] is `async` and **awaits**
/// [execute] to completion, then discards its value — the returned
/// `Future<void>` does not complete until the work finishes, so the caller
/// cannot actually forget it (it is *awaited, value discarded*, not detached).
/// The cooperative cancellation checkpoint still runs first, so a cancelled
/// context never starts the background work and [execute] is left untouched.
abstract base class ZfaBackgroundUseCase<I extends ZorphyIntentBase, O> {
  const ZfaBackgroundUseCase();

  /// Runs [execute] against a live context to completion, discarding its
  /// value, or throws the typed failure when the context is already done.
  Future<void> call(I intent, ZfaContext ctx) async {
    ctx.throwIfDone();
    await execute(intent, ctx);
  }

  /// The operation's body. Implemented by subclasses; [call] owns cancellation.
  Future<O> execute(I intent, ZfaContext ctx);
}
