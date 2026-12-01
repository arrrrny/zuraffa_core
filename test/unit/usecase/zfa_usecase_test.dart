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

/// A stream use case that emits [count] values, so a bounded backpressure
/// policy can be exercised against a fast producer.
final class _CountingStreamUseCase extends ZfaStreamUseCase<_AddIntent, int> {
  const _CountingStreamUseCase(this.count);

  final int count;

  @override
  Stream<int> execute(_AddIntent intent, ZfaContext ctx) async* {
    for (var i = 0; i < count; i++) {
      yield i;
    }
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

    test('failOnOverflow surfaces an InterruptedFailure on overflow', () async {
      final ctx = ZfaContext.root();
      final stream = const _CountingStreamUseCase(4).call(
        const _AddIntent(0, 0),
        ctx,
        backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 2),
      );
      // The producer is faster than a paused consumer: the buffer fills at
      // capacity 2, and the next value trips the overflow into a typed
      // InterruptedFailure rather than buffering without bound.
      await expectLater(
        stream.toList(),
        throwsA(
          isA<InterruptedFailure>().having(
            (f) => f.message,
            'message',
            contains('overflow'),
          ),
        ),
      );
    });

    test('dropOldest buffers to capacity and keeps the newest', () async {
      final ctx = ZfaContext.root();
      final stream = const _CountingStreamUseCase(4).call(
        const _AddIntent(0, 0),
        ctx,
        backpressure: StreamBackpressurePolicy.dropOldest(capacity: 2),
      );
      // A drop policy never fails: the stream completes with the buffered
      // window (the newest values), not the whole fast-producer burst.
      final seen = await stream.toList().timeout(Duration(seconds: 5));
      expect(seen, <int>[2, 3]);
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
}
