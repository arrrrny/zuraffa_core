import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A minimal intent for the ZFC-006 tests: [ZorphyIntentBase] is a bare marker
/// interface, so a concrete intent only needs to implement it.
final class _AddIntent implements ZorphyIntentBase {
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

void main() {
  group('ZFC-006 context-last signature', () {
    test('every UseCase call is typed (intent, context-last)', () {
      // A compile-time pin: the call method must accept exactly
      // (I intent, ZfaContext ctx) with the context LAST. Reordering the
      // parameters, or dropping the context, fails to compile here.
      final Future<int> Function(_AddIntent, ZfaContext) async_ =
          const _AddUseCase().call;
      final int Function(_AddIntent, ZfaContext) sync =
          const _CountSyncUseCase().call;
      final Stream<int> Function(_AddIntent, ZfaContext) stream =
          const _DigitsStreamUseCase().call;
      final Future<void> Function(_AddIntent, ZfaContext) background =
          _RecordBackgroundUseCase().call;
      expect(async_, isNotNull);
      expect(sync, isNotNull);
      expect(stream, isNotNull);
      expect(background, isNotNull);
    });
  });

  group('ZfaUseCase', () {
    test('runs execute against a live context and returns its value', () async {
      final ctx = ZfaContext.root();
      final result = await const _AddUseCase().call(
        const _AddIntent(2, 3),
        ctx,
      );
      expect(result, 5);
    });

    test('respects cooperative cancellation before executing', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel('stop');
      expect(
        () => const _AddUseCase().call(const _AddIntent(2, 3), ctx),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.isRetryable,
            'isRetryable',
            isFalse,
          ),
        ),
      );
    });

    test('throws the typed timeout when the deadline has passed', () {
      final ctx = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      expect(
        () => const _AddUseCase().call(const _AddIntent(2, 3), ctx),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.message, 'message', contains('Deadline'))
              .having((f) => f.isRetryable, 'isRetryable', isTrue),
        ),
      );
    });

    test('throws the typed policyDenied when the budget is exhausted', () {
      final exhausted = const CostBudget(
        maxTokens: 10,
        maxUsd: 0,
        maxRequests: 0,
      ).add(tokens: 10);
      final ctx = ZfaContext.root(budget: exhausted);
      expect(
        () => const _AddUseCase().call(const _AddIntent(2, 3), ctx),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.message, 'message', contains('CostBudget'))
              .having((f) => f.isRetryable, 'isRetryable', isFalse),
        ),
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
        throwsA(isA<AppFailure>()),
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

    test('respects cooperative cancellation before executing', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel();
      expect(
        () => const _DigitsStreamUseCase().call(const _AddIntent(7, 8), ctx),
        throwsA(isA<AppFailure>()),
      );
    });

    test('re-checks cancellation before each emission', () async {
      final ctx = ZfaContext.root();
      final stream = const _MidStreamCancelUseCase().call(
        const _AddIntent(7, 8),
        ctx,
      );
      // The first emission (7) passes the per-emission checkpoint; execute then
      // cancels the context, so the second emission (8) unwinds with the typed
      // failure instead of being delivered.
      await expectLater(stream.toList(), throwsA(isA<AppFailure>()));
    });
  });

  group('ZfaBackgroundUseCase', () {
    test('runs execute against a live context and completes', () async {
      final ctx = ZfaContext.root();
      final useCase = _RecordBackgroundUseCase();
      await useCase.call(const _AddIntent(10, 20), ctx);
      expect(useCase.executed, 30);
    });

    test('respects cooperative cancellation before executing', () async {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel();
      final useCase = _RecordBackgroundUseCase();
      await expectLater(
        useCase.call(const _AddIntent(10, 20), ctx),
        throwsA(isA<AppFailure>()),
      );
      expect(useCase.executed, 0);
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
      final subscription = StreamBackpressurePolicy.dropLatest(
        capacity: 2,
      ).pipe(source.stream).listen(received.add);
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
      StreamBackpressurePolicy.dropOldest(
        capacity: 1,
      ).pipe(source.stream).listen(received.add, onDone: () => done.complete());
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
      final subscription = StreamBackpressurePolicy.dropOldest(
        capacity: 3,
      ).pipe(source.stream).listen(received.add, onDone: () => done.complete());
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
  });

  group('ZfaStreamUseCase backpressure', () {
    test('failOnOverflow fails the use case stream on overflow', () async {
      final ctx = ZfaContext.root();
      final source = StreamController<int>();
      final failed = Completer<Object?>();
      final subscription = _PassThroughStreamUseCase(source.stream)
          .call(
            const _AddIntent(7, 8),
            ctx,
            backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 1),
          )
          .listen(
            (value) {},
            onError: (Object error) {
              if (!failed.isCompleted) failed.complete(error);
            },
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
      expect(failure, isA<InterruptedFailure>());
      await Future<void>.delayed(Duration(milliseconds: 50));
      await subscription.cancel();
      await source.close();
    });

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
