import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

/// Issue #349 — the [ZfaComputePool] contract and its deterministic in-process
/// provider.
///
/// [InlineComputePool] is the provider a Layer 2 test wires in place of the
/// isolate pool, so these tests pin the two properties that make it a faithful
/// stand-in: the work runs exactly once with the caller's input, and every
/// failure shape (a done context, a throwing callback, an already-typed
/// failure) is answered on the typed `Result` channel.
void main() {
  group('InlineComputePool', () {
    const pool = InlineComputePool();

    test('runs the work with the input and answers its value', () async {
      final result = await pool.run<int, String>(
        21,
        (input) => 'v${input * 2}',
      );

      expect(result, isA<Ok<String, AppFailure>>());
      expect(result.valueOrNull, 'v42');
    });

    test('a null context runs the work', () async {
      var ran = 0;
      final result = await pool.run<void, int>(null, (_) => ++ran);

      expect(result.valueOrNull, 1);
      expect(ran, 1);
    });

    test('a live context runs the work', () async {
      final context = ZfaContext.root();

      final result = await pool.run<int, int>(
        1,
        (input) => input + 1,
        context: context,
      );

      expect(result.valueOrNull, 2);
      expect(context.abortFailure, isNull);
    });

    test('a cancelled context answers its typed failure and never runs the '
        'work', () async {
      final cancellation = CancellationToken()..cancel('stop');
      final context = ZfaContext.root(cancellation: cancellation);
      var ran = false;

      final result = await pool.run<void, void>(
        null,
        (_) => ran = true,
        context: context,
      );

      expect(ran, isFalse);
      expect(result, isA<Err<void, AppFailure>>());
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(result.errorOrNull!.message, 'stop');
    });

    test('an expired deadline answers the timeout failure', () async {
      final context = ZfaContext.root(
        deadline: DateTime.utc(2020),
        clock: ZfaVirtualClock.atEpoch(DateTime.utc(2021)),
      );

      final result = await pool.run<void, void>(null, (_) {}, context: context);

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('a throwing callback is normalized to a typed AppFailure', () async {
      final result = await pool.run<void, void>(
        null,
        (_) => throw StateError('boom'),
      );

      expect(result, isA<Err<void, AppFailure>>());
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull!.message, contains('boom'));
    });

    test(
      'an already-typed AppFailure thrown by the work is kept as-is',
      () async {
        final failure = AppFailure.network(message: 'offline');

        final result = await pool.run<void, void>(null, (_) => throw failure);

        expect(result.errorOrNull, same(failure));
      },
    );

    test('a callback throwing ctx.throwIfCancelled() answers the exact abort '
        'failure, not UnexpectedFailure', () async {
      final cancellation = CancellationToken();
      final context = ZfaContext.root(cancellation: cancellation);

      final result = await pool.run<int, int>(1, (input) {
        cancellation.cancel('stop');
        context.throwIfCancelled(); // throws ZfaContextAbortedException
        return input + 1;
      }, context: context);

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(result.errorOrNull!.message, 'stop');
      expect(
        result.errorOrNull,
        isNot(isA<UnexpectedFailure>()),
        reason:
            'an abort must not be misclassified as a non-retryable '
            'UnexpectedFailure (issue #660)',
      );
    });

    test(
      'a context aborted after the work completed answers Err(abort), not Ok',
      () async {
        final cancellation = CancellationToken();
        final context = ZfaContext.root(cancellation: cancellation);

        final result = await pool.run<int, int>(1, (input) {
          cancellation.cancel('stop'); // aborted DURING work
          return input + 1; // the work itself completes normally
        }, context: context);

        expect(
          result.isErr,
          isTrue,
          reason: 'a post-work abort must answer Err(abort), not Ok',
        );
        expect(result.errorOrNull, isA<CancelledFailure>());
        expect(result.errorOrNull!.message, 'stop');
      },
    );
  });
}
