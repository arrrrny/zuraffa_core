import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A minimal intent for the ZFC-006 tests: [ZorphyIntentBase] is a bare marker
/// interface, so a concrete intent only needs to implement it.
final class _AddIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _AddIntent(this.a, this.b);

  final int a;
  final int b;
}

final class _AddUseCase extends ZfaUseCase<_AddIntent, int> {
  const _AddUseCase();

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async =>
      intent.a + intent.b;
}

/// Counts how often [execute] ran, so a test can prove the abort checkpoint
/// fires BEFORE the body (a cancelled context must never start the work).
final class _CountingUseCase extends ZfaUseCase<_AddIntent, int> {
  int executions = 0;

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async {
    executions++;
    return intent.a + intent.b;
  }
}

/// A body that itself throws the typed failure: call() must surface it as an
/// Err, never let it escape.
final class _ThrowingUseCase extends ZfaUseCase<_AddIntent, int> {
  const _ThrowingUseCase();

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async =>
      throw AppFailure.cancelled(message: 'from body', code: 'from_execute');
}

/// A body that throws a RAW error: call() must NOT swallow it — normalization
/// is the boundary's job (ZfaController.dispatch / the pipeline).
final class _RawThrowingUseCase extends ZfaUseCase<_AddIntent, int> {
  const _RawThrowingUseCase();

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async =>
      throw StateError('raw');
}

final class _CountSyncUseCase extends ZfaSyncUseCase<_AddIntent, int> {
  const _CountSyncUseCase();

  @override
  int execute(_AddIntent intent, ZfaContext ctx) => intent.a + intent.b;
}

final class _DigitsStreamUseCase extends ZfaStreamUseCase<_AddIntent, int> {
  const _DigitsStreamUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) =>
      Stream<int>.fromIterable(<int>[intent.a, intent.b]);
}

final class _RecordBackgroundUseCase
    extends ZfaBackgroundUseCase<_AddIntent, int> {
  _RecordBackgroundUseCase();

  int executed = 0;

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async {
    executed = intent.a + intent.b;
    return executed;
  }
}

/// A stream use case that cancels its own context after the first emission, so
/// the per-emission checkpoint in [ZfaStreamUseCase.call] is exercised.
final class _MidStreamCancelUseCase extends ZfaStreamUseCase<_AddIntent, int> {
  const _MidStreamCancelUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) async* {
    yield intent.a;
    ctx.cancellation.cancel('mid-stream');
    yield intent.b;
  }
}

/// A stream use case whose [execute] aborts synchronously: the checkpoint
/// throws before a stream is produced, so [ZfaStreamUseCase.call] must convert
/// it into an error stream instead of throwing out of the call.
final class _SyncAbortStreamUseCase extends ZfaStreamUseCase<_AddIntent, int> {
  const _SyncAbortStreamUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) {
    ctx.cancellation.cancel('sync-abort');
    ctx.throwIfCancelled();
    return const Stream<int>.empty();
  }
}

/// A stream use case over a controller the test drives, so the test can
/// observe WHEN the upstream subscription is cancelled relative to the
/// failure reaching the consumer.
final class _ControlledStreamUseCase extends ZfaStreamUseCase<_AddIntent, int> {
  _ControlledStreamUseCase(this.upstream);

  final StreamController<int> upstream;

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) => upstream.stream;
}

/// A stream use case that advances the context's virtual clock past the
/// deadline between emissions, so the per-emission checkpoint (not the
/// cancellation listener) is what aborts it.
final class _DeadlinePassingStreamUseCase
    extends ZfaStreamUseCase<_AddIntent, int> {
  const _DeadlinePassingStreamUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) async* {
    yield intent.a;
    (ctx.clock as ZfaVirtualClock).advance(const Duration(seconds: 2));
    yield intent.b;
  }
}

/// A stream use case that cancels its context synchronously inside
/// [execute] and only then returns the source, so the subscription is created
/// after termination already started.
final class _CancelDuringExecuteStreamUseCase
    extends ZfaStreamUseCase<_AddIntent, int> {
  _CancelDuringExecuteStreamUseCase(this.upstream);

  final StreamController<int> upstream;

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) {
    ctx.cancellation.cancel('during-execute');
    return upstream.stream;
  }
}

/// A stream use case whose [execute] throws the typed abort directly, without
/// cancelling the token first, so the catch around [execute] is the only path
/// that can deliver the failure.
final class _ThrowingAbortStreamUseCase
    extends ZfaStreamUseCase<_AddIntent, int> {
  const _ThrowingAbortStreamUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) =>
      throw ZfaContextAbortedException(AppFailure.timeout(message: 'sync'));
}

/// A stream use case whose [execute] throws a raw non-abort error
/// synchronously: the throw must terminate the stream (one failure, then
/// done), never escape `onListen` into the zone.
final class _RawThrowingStreamUseCase
    extends ZfaStreamUseCase<_AddIntent, int> {
  const _RawThrowingStreamUseCase();

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) =>
      throw StateError('boom');
}

/// A background use case that aborts mid-execution: the body cancels the
/// context and hits the checkpoint, so `call` must answer `Err`, not throw.
final class _AbortingBackgroundUseCase
    extends ZfaBackgroundUseCase<_AddIntent, int> {
  const _AbortingBackgroundUseCase();

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async {
    ctx.cancellation.cancel('mid-execution');
    ctx.throwIfCancelled();
    return 0;
  }
}

final class _ThrowingFailureBackgroundUseCase
    extends ZfaBackgroundUseCase<_AddIntent, int> {
  const _ThrowingFailureBackgroundUseCase(this.failure);

  final AppFailure failure;

  @override
  Future<int> execute(_AddIntent intent, ZfaContext ctx) async {
    throw failure;
  }
}

void main() {
  group('ZFC-006 context-last signature', () {
    test('every UseCase call is typed (intent, context-last)', () {
      // A compile-time pin: the call method must accept exactly
      // (I intent, ZfaContext ctx) with the context LAST. Reordering the
      // parameters, or dropping the context, fails to compile here.
      //
      // The async and background calls return a Result (zuraffa_core#73,
      // #293); the sync sibling keeps its throwing contract and the stream
      // sibling surfaces an abort as a stream error, so their pins are
      // unchanged — this pin is what keeps the family honest about which
      // sibling converts the abort and which propagates it.
      final Future<Result<int, AppFailure>> Function(_AddIntent, ZfaContext)
      async_ = const _AddUseCase().call;
      final int Function(_AddIntent, ZfaContext) sync =
          const _CountSyncUseCase().call;
      final Stream<int> Function(_AddIntent, ZfaContext) stream =
          const _DigitsStreamUseCase().call;
      final Future<Result<void, AppFailure>> Function(_AddIntent, ZfaContext)
      background = _RecordBackgroundUseCase().call;
      expect(async_, isNotNull);
      expect(sync, isNotNull);
      expect(stream, isNotNull);
      expect(background, isNotNull);
    });
  });

  group('ZfaUseCase', () {
    test('runs execute against a live context and returns Ok(value)', () async {
      final ctx = ZfaContext.root();
      final result = await const _AddUseCase().call(
        const _AddIntent(2, 3),
        ctx,
      );
      expect(result, isA<Ok<int, AppFailure>>());
      expect((result as Ok<int, AppFailure>).value, 5);
    });

    test('never runs execute against a cancelled context', () async {
      final ctx = ZfaContext.root();
      final useCase = _CountingUseCase();
      ctx.cancellation.cancel('stop');
      final result = await useCase.call(const _AddIntent(2, 3), ctx);
      expect(result, isA<Err<int, AppFailure>>());
      expect(useCase.executions, 0);
    });

    test('returns Err (never throws) when the context is cancelled', () async {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel('stop');
      final result = await const _AddUseCase().call(
        const _AddIntent(2, 3),
        ctx,
      );
      await expectLater(
        Future<Result<int, AppFailure>>.value(result),
        completion(isA<Err<int, AppFailure>>()),
      );
      final failure = (result as Err<int, AppFailure>).failure;
      expect(failure, isA<CancelledFailure>());
      expect(failure.isRetryable, isFalse);
    });

    test(
      'returns Err with the typed timeout when the deadline has passed',
      () async {
        final ctx = ZfaContext.root(
          deadline: DateTime.now().subtract(const Duration(seconds: 1)),
        );
        final result = await const _AddUseCase().call(
          const _AddIntent(2, 3),
          ctx,
        );
        final failure = (result as Err<int, AppFailure>).failure;
        expect(failure, isA<TimeoutFailure>());
        expect(failure.message, contains('Deadline'));
        expect(failure.isRetryable, isTrue);
      },
    );

    test(
      'returns Err with the typed policyDenied when the budget is exhausted',
      () async {
        final exhausted = const CostBudget(
          maxTokens: 10,
          maxUsd: 0,
          maxRequests: 0,
        ).add(tokens: 10);
        final ctx = ZfaContext.root(budget: exhausted);
        final result = await const _AddUseCase().call(
          const _AddIntent(2, 3),
          ctx,
        );
        final failure = (result as Err<int, AppFailure>).failure;
        expect(failure, isA<PolicyDeniedFailure>());
        expect(failure.message, contains('CostBudget'));
        expect(failure.isRetryable, isFalse);
      },
    );

    test(
      'returns Err when execute itself throws the typed AppFailure',
      () async {
        final result = await const _ThrowingUseCase().call(
          const _AddIntent(1, 1),
          ZfaContext.root(),
        );
        expect(result, isA<Err<int, AppFailure>>());
        final failure = (result as Err<int, AppFailure>).failure;
        expect(failure, isA<CancelledFailure>());
        expect(failure.code, 'from_execute');
      },
    );

    test('a raw exception escaping execute is NOT swallowed by call', () async {
      // AGENTS.md rule 4 is enforced at BOUNDARIES (ZfaController.dispatch,
      // the pipeline), not inside the use-case template: call() converts only
      // the typed abort, so a raw error stays observable and the boundary's
      // AppFailure.from normalization still has something to normalize.
      await expectLater(
        const _RawThrowingUseCase().call(
          const _AddIntent(1, 1),
          ZfaContext.root(),
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('ZfaSyncUseCase', () {
    test('runs execute synchronously against a live context', () {
      final ctx = ZfaContext.root();
      final result = const _CountSyncUseCase().call(
        const _AddIntent(4, 5),
        ctx,
      );
      expect(result, 9);
    });

    test('respects cooperative cancellation before executing', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel();
      expect(
        () => const _CountSyncUseCase().call(const _AddIntent(4, 5), ctx),
        throwsA(
          isA<ZfaContextAbortedException>().having(
            (e) => e.failure,
            'failure',
            isA<CancelledFailure>(),
          ),
        ),
      );
    });
  });

  group('ZfaStreamUseCase', () {
    test(
      'returns the stream execute produces against a live context',
      () async {
        final ctx = ZfaContext.root();
        final stream = const _DigitsStreamUseCase().call(
          const _AddIntent(7, 8),
          ctx,
        );
        expect(await stream.toList(), <int>[7, 8]);
      },
    );

    test('surfaces a pre-start abort as an AppFailure stream error', () async {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel();
      // No synchronous throw: the abort is delivered on the stream, so the
      // call itself always returns a stream.
      final stream = const _DigitsStreamUseCase().call(
        const _AddIntent(7, 8),
        ctx,
      );
      await expectLater(stream, emitsError(isA<CancelledFailure>()));
    });

    test(
      'surfaces a synchronous execute abort as an AppFailure stream error',
      () async {
        final stream = const _SyncAbortStreamUseCase().call(
          const _AddIntent(7, 8),
          ZfaContext.root(),
        );
        await expectLater(stream, emitsError(isA<CancelledFailure>()));
      },
    );

    test('re-checks cancellation before each emission, then errors and closes', () async {
      final ctx = ZfaContext.root();
      final received = <int>[];
      Object? failure;
      final closed = Completer<void>();
      const _MidStreamCancelUseCase()
          .call(const _AddIntent(7, 8), ctx)
          .listen(
            received.add,
            onError: (Object error) => failure = error,
            onDone: closed.complete,
          );
      // The first emission (7) passes the per-emission checkpoint; execute then
      // cancels the context, so the second emission (8) becomes an unwrapped
      // AppFailure error, immediately followed by the stream closing (so an
      // `await for` loop exits instead of hanging). The timeout proves close.
      await closed.future.timeout(const Duration(seconds: 5));
      expect(failure, isA<CancelledFailure>());
      expect(received, <int>[7]);
    });

    test(
      'a pre-start abort never throws from call and closes after the error',
      () async {
        final ctx = ZfaContext.root();
        ctx.cancellation.cancel('pre');
        late Stream<int> stream;
        // The lazy controller defers the abort to onListen, so building the
        // stream is always safe.
        expect(() {
          stream = const _DigitsStreamUseCase().call(
            const _AddIntent(7, 8),
            ctx,
          );
        }, returnsNormally);
        await expectLater(
          stream,
          emitsInOrder(<Object>[
            emitsError(isA<CancelledFailure>()),
            emitsDone,
          ]),
        );
      },
    );

    test('a synchronous execute abort never throws from call and closes after '
        'the error', () async {
      late Stream<int> stream;
      expect(() {
        stream = const _SyncAbortStreamUseCase().call(
          const _AddIntent(7, 8),
          ZfaContext.root(),
        );
      }, returnsNormally);
      await expectLater(
        stream,
        emitsInOrder(<Object>[emitsError(isA<CancelledFailure>()), emitsDone]),
      );
    });

    test(
      'cancels the upstream subscription before delivering the failure',
      () async {
        final ctx = ZfaContext.root();
        final upstream = StreamController<int>();
        var upstreamCancelled = false;
        upstream.onCancel = () {
          upstreamCancelled = true;
        };
        Object? failure;
        var cancelledBeforeFailure = false;
        final closed = Completer<void>();
        _ControlledStreamUseCase(upstream)
            .call(const _AddIntent(7, 8), ctx)
            .listen(
              (_) {},
              onError: (Object error) {
                failure = error;
                cancelledBeforeFailure = upstreamCancelled;
              },
              onDone: closed.complete,
            );
        ctx.cancellation.cancel('mid-stream');
        await closed.future.timeout(const Duration(seconds: 5));
        expect(failure, isA<CancelledFailure>());
        expect(cancelledBeforeFailure, isTrue);
        expect(ctx.cancellation.cancelListenerCount, 0);
        await upstream.close();
      },
    );

    test('delivers the failure and closes when the upstream cancel never completes', () async {
      final ctx = ZfaContext.root();
      final upstream = StreamController<int>();
      final cancelGate = Completer<void>();
      // A source parked in an await: its cancel future does not complete
      // until the test opens the gate, so awaiting it before delivering the
      // failure would hang the consumer forever.
      upstream.onCancel = () => cancelGate.future;
      final errors = <Object>[];
      final closed = Completer<void>();
      _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(7, 8), ctx)
          .listen((_) {}, onError: errors.add, onDone: closed.complete);
      ctx.cancellation.cancel('wedged');
      // The timeout proves the failure reaches the consumer and the stream
      // closes even though the upstream cancel has not completed.
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors.single, isA<CancelledFailure>());
      expect(ctx.cancellation.cancelListenerCount, 0);
      cancelGate.complete();
      await upstream.close();
    });

    test('a consumer cancel cancels the upstream subscription', () async {
      final ctx = ZfaContext.root();
      final upstream = StreamController<int>();
      var upstreamCancelled = false;
      upstream.onCancel = () {
        upstreamCancelled = true;
      };
      final subscription = _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(7, 8), ctx)
          .listen((_) {});
      await subscription.cancel();
      expect(upstreamCancelled, isTrue);
      expect(ctx.cancellation.cancelListenerCount, 0);
      await upstream.close();
    });

    test('concurrent cancel and failOnOverflow deliver exactly one failure and '
        'close once', () async {
      final ctx = ZfaContext.root();
      final upstream = StreamController<int>();
      final values = <int>[];
      final errors = <Object>[];
      final closed = Completer<void>();
      final subscription = _ControlledStreamUseCase(upstream)
          .call(
            const _AddIntent(1, 2),
            ctx,
            backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 1),
          )
          .listen(values.add, onError: errors.add, onDone: closed.complete);
      subscription.pause();
      upstream.add(10);
      await Future<void>.delayed(Duration.zero);
      // The buffer is full, so this one overflows the policy (which cancels
      // its source and queues the interrupted failure)...
      upstream.add(20);
      await Future<void>.delayed(Duration.zero);
      // ...while the context is cancelled, racing the queued overflow.
      ctx.cancellation.cancel('race');
      subscription.resume();
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors, hasLength(1));
      expect(values.length, lessThanOrEqualTo(1));
      await subscription.cancel();
      await upstream.close();
    });

    test('cancel after upstream done is a no-op', () async {
      final ctx = ZfaContext.root();
      final upstream = StreamController<int>();
      final errors = <Object>[];
      final closed = Completer<void>();
      _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(1, 2), ctx)
          .listen((_) {}, onError: errors.add, onDone: closed.complete);
      await upstream.close();
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors, isEmpty);
      ctx.cancellation.cancel('late');
      expect(ctx.cancellation.cancelListenerCount, 0);
    });

    test('concurrent cancel and upstream done close exactly once', () async {
      final ctx = ZfaContext.root();
      final upstream = StreamController<int>();
      final errors = <Object>[];
      final closed = Completer<void>();
      _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(1, 2), ctx)
          .listen((_) {}, onError: errors.add, onDone: closed.complete);
      unawaited(upstream.close());
      ctx.cancellation.cancel('race');
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors.length, lessThanOrEqualTo(1));
    });

    test('aborts on a deadline that passes mid-stream', () async {
      final clock = ZfaVirtualClock(0);
      final ctx = ZfaContext.root(
        deadline: clock.now.add(const Duration(seconds: 1)),
        clock: clock,
      );
      final received = <int>[];
      Object? failure;
      final closed = Completer<void>();
      const _DeadlinePassingStreamUseCase()
          .call(const _AddIntent(7, 8), ctx)
          .listen(
            received.add,
            onError: (Object error) => failure = error,
            onDone: closed.complete,
          );
      await closed.future.timeout(const Duration(seconds: 5));
      expect(received, <int>[7]);
      expect(failure, isA<TimeoutFailure>());
    });

    test(
      'cancels a subscription created after a synchronous execute cancel',
      () async {
        final upstream = StreamController<int>();
        var upstreamCancelled = false;
        upstream.onCancel = () {
          upstreamCancelled = true;
        };
        final errors = <Object>[];
        var cancelledWhenErrorArrived = false;
        final closed = Completer<void>();
        _CancelDuringExecuteStreamUseCase(upstream)
            .call(const _AddIntent(7, 8), ZfaContext.root())
            .listen(
              (_) {},
              onError: (Object error) {
                errors.add(error);
                cancelledWhenErrorArrived = upstreamCancelled;
              },
              onDone: closed.complete,
            );
        await closed.future.timeout(const Duration(seconds: 5));
        expect(errors.single, isA<CancelledFailure>());
        // The subscription is created AFTER the synchronous terminate began,
        // so it is cancelled explicitly: by the time the failure reaches the
        // consumer, the source is already gone (not merely cancelled when the
        // done event tears the subscription down).
        expect(cancelledWhenErrorArrived, isTrue);
        expect(upstreamCancelled, isTrue);
        await upstream.close();
      },
    );

    test(
      'a synchronous execute abort throwing directly closes the stream',
      () async {
        late Stream<int> stream;
        expect(() {
          stream = const _ThrowingAbortStreamUseCase().call(
            const _AddIntent(7, 8),
            ZfaContext.root(),
          );
        }, returnsNormally);
        await expectLater(
          stream,
          emitsInOrder(<Object>[emitsError(isA<TimeoutFailure>()), emitsDone]),
        );
      },
    );

    test(
      'a synchronous non-abort throw from execute terminates the stream',
      () async {
        final ctx = ZfaContext.root();
        late Stream<int> stream;
        // The throw happens inside onListen, which must convert it into a
        // stream error + done: an escaping throw would reach the zone's
        // uncaught handler and leave the consumer hanging with no events.
        expect(() {
          stream = const _RawThrowingStreamUseCase().call(
            const _AddIntent(7, 8),
            ctx,
          );
        }, returnsNormally);
        await expectLater(
          stream,
          emitsInOrder(<Object>[
            emitsError(isA<UnexpectedFailure>()),
            emitsDone,
          ]),
        );
        expect(ctx.cancellation.cancelListenerCount, 0);
      },
    );

    test(
      'normalizes an unexpected upstream error into an AppFailure',
      () async {
        final upstream = StreamController<int>();
        final errors = <Object>[];
        final closed = Completer<void>();
        _ControlledStreamUseCase(upstream)
            .call(const _AddIntent(1, 2), ZfaContext.root())
            .listen((_) {}, onError: errors.add, onDone: closed.complete);
        upstream.addError(StateError('boom'));
        await closed.future.timeout(const Duration(seconds: 5));
        expect(errors.single, isA<UnexpectedFailure>());
        await upstream.close();
      },
    );

    test('forwards a typed upstream failure unchanged', () async {
      final upstream = StreamController<int>();
      final errors = <Object>[];
      final closed = Completer<void>();
      final failure = AppFailure.interrupted(message: 'stop', code: 'stop');
      _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(1, 2), ZfaContext.root())
          .listen((_) {}, onError: errors.add, onDone: closed.complete);
      upstream.addError(failure);
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors.single, same(failure));
      await upstream.close();
    });

    test('unwraps a ZfaContextAbortedException from upstream', () async {
      final upstream = StreamController<int>();
      final errors = <Object>[];
      final closed = Completer<void>();
      _ControlledStreamUseCase(upstream)
          .call(const _AddIntent(1, 2), ZfaContext.root())
          .listen((_) {}, onError: errors.add, onDone: closed.complete);
      upstream.addError(
        ZfaContextAbortedException(AppFailure.timeout(message: 'late')),
      );
      await closed.future.timeout(const Duration(seconds: 5));
      expect(errors.single, isA<TimeoutFailure>());
      await upstream.close();
    });
  });

  group('ZfaBackgroundUseCase', () {
    test('runs execute against a live context and returns Ok(null)', () async {
      final ctx = ZfaContext.root();
      final useCase = _RecordBackgroundUseCase();
      final result = await useCase.call(const _AddIntent(10, 20), ctx);
      expect(result, isA<Ok<void, AppFailure>>());
      expect(useCase.executed, 30);
    });

    test(
      'returns Err (never throws) when cancelled before executing',
      () async {
        final ctx = ZfaContext.root();
        ctx.cancellation.cancel();
        final useCase = _RecordBackgroundUseCase();
        final result = await useCase.call(const _AddIntent(10, 20), ctx);
        expect(result, isA<Err<void, AppFailure>>());
        expect(
          (result as Err<void, AppFailure>).failure,
          isA<CancelledFailure>(),
        );
        expect(useCase.executed, 0);
      },
    );

    test('returns Err when execute aborts mid-execution', () async {
      final result = await const _AbortingBackgroundUseCase().call(
        const _AddIntent(10, 20),
        ZfaContext.root(),
      );
      expect(result, isA<Err<void, AppFailure>>());
      expect(
        (result as Err<void, AppFailure>).failure,
        isA<CancelledFailure>(),
      );
    });

    test('returns Err when execute throws a typed AppFailure', () async {
      final expected = AppFailure.network(
        message: 'offline',
        reason: NetworkFailureReason.offline,
      );
      final result = await _ThrowingFailureBackgroundUseCase(expected)
          .call(const _AddIntent(10, 20), ZfaContext.root());
      expect(result, isA<Err<void, AppFailure>>());
      expect((result as Err<void, AppFailure>).failure, same(expected));
    });
  });

  group('StreamBackpressurePolicy', () {
    test(
      'dropOldest evicts the oldest buffered emission on overflow',
      () async {
        final source = StreamController<int>();
        final received = <int>[];
        final done = Completer<void>();
        final subscription = StreamBackpressurePolicy.dropOldest(capacity: 2)
            .pipe(source.stream)
            .listen(received.add, onDone: () => done.complete());
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        // Four values arrive while the consumer is paused: capacity 2 keeps the
        // two NEWEST (c, d) and evicts a, then b.
        for (final value in const <int>[1, 2, 3, 4]) {
          source.add(value);
        }
        await Future<void>.delayed(Duration.zero);
        subscription.resume();
        await Future<void>.delayed(Duration(milliseconds: 50));

        expect(received, const <int>[3, 4]);
        await subscription.cancel();
        await source.close();
      },
    );

    test('dropLatest drops the newest emission on overflow', () async {
      final source = StreamController<int>();
      final received = <int>[];
      final subscription = StreamBackpressurePolicy.dropLatest(capacity: 2)
          .pipe(source.stream)
          .listen(received.add);
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // The two oldest are kept; every overflowing value is dropped instead.
      for (final value in const <int>[1, 2, 3, 4, 5]) {
        source.add(value);
      }
      await Future<void>.delayed(Duration.zero);
      subscription.resume();
      await Future<void>.delayed(Duration(milliseconds: 50));

      expect(received, const <int>[1, 2]);
      await subscription.cancel();
      await source.close();
    });

    test('failOnOverflow surfaces InterruptedFailure on the stream', () async {
      final source = StreamController<int>();
      final received = <int>[];
      final failed = Completer<Object?>();
      final subscription = StreamBackpressurePolicy.failOnOverflow(capacity: 2)
          .pipe(source.stream)
          .listen(
            received.add,
            onError: (Object error) {
              if (!failed.isCompleted) failed.complete(error);
            },
          );
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // The first two fill the buffer; the third overflows and fails the
      // stream with the typed interrupted failure.
      for (final value in const <int>[1, 2, 3]) {
        source.add(value);
      }
      await Future<void>.delayed(Duration.zero);
      subscription.resume();
      final failure = await failed.future.timeout(Duration(seconds: 5));
      expect(failure, isA<InterruptedFailure>());
      // Values accepted BEFORE the overflow still deliver, in order.
      expect(received, const <int>[1, 2]);
      await subscription.cancel();
      await source.close();
    });

    test(
      'failOnOverflow stops consuming the source after the failure',
      () async {
        final source = StreamController<int>();
        final received = <int>[];
        final done = Completer<void>();
        final subscription =
            StreamBackpressurePolicy.failOnOverflow(capacity: 1)
                .pipe(source.stream)
                .listen(
                  received.add,
                  onDone: () {
                    if (!done.isCompleted) done.complete();
                  },
                  onError: (Object error) {},
                );
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        source.add(1); // fills the buffer
        await Future<void>.delayed(Duration.zero);
        source.add(2); // overflows: the stream fails and closes
        await Future<void>.delayed(Duration.zero);
        subscription.resume();

        await done.future.timeout(Duration(seconds: 5));
        // Events pushed after the failure are never consumed.
        source.add(3);
        await Future<void>.delayed(Duration(milliseconds: 50));
        expect(received, const <int>[1]);
        await subscription.cancel();
        await source.close();
      },
    );

    test('forwards in order while the consumer keeps up', () async {
      final source = StreamController<int>();
      final received = <int>[];
      final done = Completer<void>();
      StreamBackpressurePolicy.dropOldest(capacity: 1)
          .pipe(source.stream)
          .listen(received.add, onDone: () => done.complete());
      for (final value in const <int>[1, 2, 3]) {
        source.add(value);
      }
      await source.close();
      await done.future.timeout(Duration(seconds: 5));
      expect(received, const <int>[1, 2, 3]);
    });

    test('drains the buffer in order on resume, then forwards live', () async {
      final source = StreamController<int>();
      final received = <int>[];
      final done = Completer<void>();
      final subscription = StreamBackpressurePolicy.dropOldest(capacity: 3)
          .pipe(source.stream)
          .listen(received.add, onDone: () => done.complete());
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      source.add(1);
      source.add(2);
      await Future<void>.delayed(Duration.zero);
      subscription.resume();
      // Buffer drained first (1, 2), then live values forward in order.
      source.add(3);
      source.add(4);
      await Future<void>.delayed(Duration.zero);
      await source.close();

      await done.future.timeout(Duration(seconds: 5));
      await subscription.cancel();
      expect(received, const <int>[1, 2, 3, 4]);
    });

    test(
      'flushes the buffer before closing when the source ends while paused',
      () async {
        final source = StreamController<int>();
        final received = <int>[];
        final done = Completer<void>();
        final subscription = StreamBackpressurePolicy.dropOldest(capacity: 2)
            .pipe(source.stream)
            .listen(received.add, onDone: () => done.complete());
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        source.add(1);
        await Future<void>.delayed(Duration.zero);
        await source.close();
        subscription.resume();

        await done.future.timeout(Duration(seconds: 5));
        await subscription.cancel();
        expect(received, const <int>[1]);
      },
    );

    test(
      'forwards a source failure immediately instead of buffering it',
      () async {
        final source = StreamController<int>();
        final received = <int>[];
        final failed = Completer<Object?>();
        final subscription = StreamBackpressurePolicy.dropOldest(capacity: 2)
            .pipe(source.stream)
            .listen(
              received.add,
              onError: (Object error) {
                if (!failed.isCompleted) failed.complete(error);
              },
            );
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        source.add(1);
        source.addError(StateError('mid-stream failure'));
        await Future<void>.delayed(Duration.zero);
        subscription.resume();

        final failure = await failed.future.timeout(Duration(seconds: 5));
        expect(failure, isA<StateError>());
        await subscription.cancel();
        await source.close();
      },
    );

    test('cancelling the consumer cancels the upstream subscription', () async {
      var sourceCancelled = false;
      final source = StreamController<int>(
        onCancel: () => sourceCancelled = true,
      );
      final subscription = StreamBackpressurePolicy.dropOldest(capacity: 2)
          .pipe(source.stream)
          .listen((_) {});
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);
      source.add(1);
      await Future<void>.delayed(Duration.zero);

      await subscription.cancel();

      // Without an `onCancel`, the paused upstream subscription stays alive
      // and keeps buffering into the policy's buffer forever.
      expect(sourceCancelled, isTrue);
      expect(source.hasListener, isFalse);
      await source.close();
    });

    test('refuses a capacity below 1 on every variant', () {
      expect(
        () => StreamBackpressurePolicy.dropOldest(capacity: 0),
        throwsArgumentError,
      );
      expect(
        () => StreamBackpressurePolicy.dropLatest(capacity: 0),
        throwsArgumentError,
      );
      expect(
        () => StreamBackpressurePolicy.failOnOverflow(capacity: 0),
        throwsArgumentError,
      );
      expect(
        () => StreamBackpressurePolicy.dropOldest(capacity: -1),
        throwsArgumentError,
      );
      // Pin the message so the `zero+capacity` wording is asserted, not just
      // the throw (kills the arith `+`->`-` mutant on the message text).
      expect(
        () => StreamBackpressurePolicy.dropOldest(capacity: 0),
        throwsA(
          isA<ArgumentError>().having(
            (Object error) => (error as ArgumentError).message,
            'message',
            contains('zero+capacity'),
          ),
        ),
      );
    });

    test('dropOldest drains a 5000-capacity buffer in order (large-capacity guard)', () async {
      final source = StreamController<int>();
      final received = <int>[];
      final done = Completer<void>();
      final subscription = StreamBackpressurePolicy.dropOldest(capacity: 5000)
          .pipe(source.stream)
          .listen(received.add, onDone: () => done.complete());
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // Fill the whole 5000-slot buffer, then overflow it with 20 more so
      // every eviction walks the front of the window (the O(C^2) path the
      // List buffer paid with removeAt(0)); the drain must still deliver
      // exactly the newest 5000, in order.
      final batch = List<int>.generate(5020, (i) => i + 1);
      for (final value in batch) {
        source.add(value);
      }
      await Future<void>.delayed(Duration.zero);
      subscription.resume();
      await source.close();

      await done.future.timeout(const Duration(seconds: 5));
      await subscription.cancel();
      expect(received, batch.sublist(20));
    });
  });

  group('ZfaStreamUseCase backpressure', () {
    test(
      'failOnOverflow surfaces an unwrapped AppFailure and closes',
      () async {
        final ctx = ZfaContext.root();
        final source = StreamController<int>();
        final failed = Completer<Object?>();
        final closed = Completer<void>();
        final subscription = _PassThroughStreamUseCase(source.stream)
            .call(
              const _AddIntent(7, 8),
              ctx,
              backpressure: StreamBackpressurePolicy.failOnOverflow(
                capacity: 1,
              ),
            )
            .listen(
              (value) {},
              onError: (Object error) {
                if (!failed.isCompleted) failed.complete(error);
              },
              onDone: closed.complete,
            );
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        source.add(1);
        await Future<void>.delayed(Duration.zero);
        source.add(2);
        await Future<void>.delayed(Duration.zero);
        subscription.resume();

        final failure = await failed.future.timeout(Duration(seconds: 5));
        // The error is the typed AppFailure itself, never a wrapper.
        expect(failure, isA<AppFailure>());
        expect(failure, isA<InterruptedFailure>());
        // Clean close: the use case stream is done after the failure.
        await closed.future.timeout(const Duration(seconds: 5));
        await subscription.cancel();
        await source.close();
      },
    );

    test(
      'dropOldest delivers the newest emissions through the use case',
      () async {
        final ctx = ZfaContext.root();
        final source = StreamController<int>();
        final received = <int>[];
        final subscription = _PassThroughStreamUseCase(source.stream)
            .call(
              const _AddIntent(7, 8),
              ctx,
              backpressure: StreamBackpressurePolicy.dropOldest(capacity: 1),
            )
            .listen(received.add);
        await Future<void>.delayed(Duration.zero);
        subscription.pause();
        await Future<void>.delayed(Duration.zero);

        source.add(1);
        source.add(2);
        await Future<void>.delayed(Duration.zero);
        subscription.resume();

        await Future<void>.delayed(Duration(milliseconds: 50));
        expect(received, const <int>[2]);
        await subscription.cancel();
        await source.close();
      },
    );
  });

  group('StreamBackpressurePolicy cancel hardening (#693)', () {
    test('a throwing upstream cancel during overflow is swallowed and one failure still arrives', () async {
      final uncaught = <Object>[];
      final values = <int>[];
      final errors = <Object>[];
      final closed = Completer<void>();
      final scenarioDone = Completer<void>();

      Future<void> scenario() async {
        final ctx = ZfaContext.root();
        final source = StreamController<int>(
          onCancel: () async => throw StateError('source cancel boom'),
        );
        final subscription = _ControlledStreamUseCase(source)
            .call(
              const _AddIntent(1, 2),
              ctx,
              backpressure: StreamBackpressurePolicy.failOnOverflow(
                capacity: 1,
              ),
            )
            .listen(values.add, onError: errors.add, onDone: closed.complete);
        subscription.pause();
        source.add(10);
        await Future<void>.delayed(Duration.zero);
        source.add(
          20,
        ); // overflow: cancels the source (throwing) and queues the failure
        await Future<void>.delayed(Duration.zero);
        subscription.resume();
        await closed.future.timeout(const Duration(seconds: 5));
        expect(errors, hasLength(1));
        expect(errors.single, isA<AppFailure>());
        expect(values, isNotEmpty);
        await subscription.cancel();
        await source.close();
      }

      runZonedGuarded<void>(() {
        unawaited(
          scenario().then(
            (_) => scenarioDone.complete(),
            onError: scenarioDone.completeError,
          ),
        );
      }, (error, stackTrace) => uncaught.add(error));
      await scenarioDone.future;
      // Let an unawaited cancel error surface before asserting.
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(
        uncaught,
        isEmpty,
        reason:
            'a throwing upstream cancel must not surface as an unhandled error',
      );
    });

    test('cancelling a paused pipe with buffered emissions closes cleanly and drops them', () async {
      final ctx = ZfaContext.root();
      final source = StreamController<int>();
      final values = <int>[];
      final errors = <Object>[];
      final subscription = _ControlledStreamUseCase(source)
          .call(
            const _AddIntent(1, 2),
            ctx,
            backpressure: StreamBackpressurePolicy.dropOldest(capacity: 2),
          )
          .listen(values.add, onError: errors.add);
      subscription.pause();
      source.add(1);
      source.add(2);
      await Future<void>.delayed(Duration.zero);
      await subscription
          .cancel(); // cancels the pipe while it holds 2 buffered emissions
      expect(errors, isEmpty);
      expect(values, isEmpty); // buffered emissions are dropped on cancel
      source.add(
        3,
      ); // a late source emission after cancel must not throw into the zone
      await Future<void>.delayed(Duration.zero);
      expect(errors, isEmpty);
      await source.close();
    });
  });
}

/// A streaming use case that emits every value of the stream it was built
/// with — the pass-through the backpressure tests bound.
final class _PassThroughStreamUseCase
    extends ZfaStreamUseCase<_AddIntent, int> {
  const _PassThroughStreamUseCase(this.source);

  final Stream<int> source;

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) => source;
}
