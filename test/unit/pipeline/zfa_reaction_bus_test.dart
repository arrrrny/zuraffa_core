// A mutant that makes ZfaReactionBus.run buffer forever leaves every unbounded
// await hanging, and the mutation gate grades a hung test "not killed" (a
// timeout proves nothing about the mutant). Failing in seconds turns the hang
// into a kill: under the worst such mutant the gate command now finishes red
// well inside its per-mutant timeout.
@Timeout(Duration(seconds: 2))
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/src/runtime/pipeline/zfa_reaction_buffer.dart';

/// A codec that round-trips any intent through its runtime type name and a
/// single `value` slot, so the dead-letter tests need no generated intent.
final class _AnyCodec implements ZfaReactionIntentCodec {
  @override
  String intentName(Object? intent) => '${intent.runtimeType}';

  @override
  Map<String, Object?> encode(Object? intent) => <String, Object?>{
    'value': intent,
  };

  @override
  Object? decode(String intentName, Map<String, Object?> wire) => wire['value'];
}

Result<Object?, AppFailure> _ok(Object? value) =>
    Result<Object?, AppFailure>.ok(value);

Result<Object?, AppFailure> _err(AppFailure failure) =>
    Result<Object?, AppFailure>.err(failure);

/// A clock whose sleep never returns: the backoff can then end only through
/// another signal (cancellation), which is exactly what the abort test proves.
final class _HangingClock implements ZfaClock {
  _HangingClock(this._now);

  final DateTime _now;
  final Completer<void> _started = Completer<void>();

  Future<void> get sleepStarted => _started.future;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) {
    if (!_started.isCompleted) _started.complete();
    return Completer<void>().future;
  }

  @override
  Timer createTimer(Duration by, void Function() callback) {
    // The backoff now rides createTimer (not sleep); signal the started point
    // from either wait so the abort-on-cancel test can proceed.
    if (!_started.isCompleted) _started.complete();
    return Timer(by, callback);
  }
}

/// A deterministic clock whose [createTimer] advances simulated time and fires,
/// so a createTimer-based backoff stays provable under virtual time. The
/// canonical [ZfaVirtualClock] advances only via [ZfaClock.sleep] (its
/// `createTimer` waits for an external `advance`, which the backoff never
/// calls), so the backoff paths use this seam instead.
final class _AdvancingVirtualClock implements ZfaClock {
  _AdvancingVirtualClock([DateTime? start])
    : _start = start ?? DateTime.utc(2026, 1, 1),
      _now = start ?? DateTime.utc(2026, 1, 1);

  final DateTime _start;
  DateTime _now;

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  Duration get elapsed => _now.difference(_start);

  @override
  Future<void> sleep(Duration by) async {
    _now = _now.add(by);
  }

  @override
  Timer createTimer(Duration by, void Function() callback) {
    _now = _now.add(by);
    return Timer(Duration.zero, callback);
  }
}

/// A clock with a synchronous advance, so a retry test can cross a context
/// deadline inside the backoff computation (which runs before the deadline
/// check) without real time or a dispatch-level abort.
class _TestClock implements ZfaClock {
  _TestClock([DateTime? start]) : _now = start ?? DateTime.utc(2026, 1, 1);

  DateTime _now;

  void advance(Duration by) => _now = _now.add(by);

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) {
    _now = _now.add(by);
    return Future<void>.value();
  }

  @override
  Timer createTimer(Duration by, void Function() callback) {
    _now = _now.add(by);
    return Timer(Duration.zero, callback);
  }
}

/// A dead letter whose storage always fails.
final class _ThrowingDeadLetter implements ZfaReactionDeadLetter {
  @override
  Future<String> write(ZfaReactionDeadLetterEntry entry) async =>
      throw StateError('dead letter disk full');

  @override
  Future<List<ZfaReactionDeadLetterEntry>> readAll() async => const [];

  @override
  Future<void> remove(String entryId) async {}
}

Duration _fiveMinutes(int attempt) => const Duration(minutes: 5);

void main() {
  group('ZfaReactionBus construction', () {
    test('rejects a zero buffered-run allowance, naming the bound', () {
      expect(
        () => ZfaReactionBus(maxBufferedRuns: 0),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'maxBufferedRuns')
              .having(
                (e) => e.message,
                'message',
                contains('at least one buffered run'),
              ),
        ),
      );
    });

    test('rejects a zero cascade depth, naming the bound', () {
      expect(
        () => ZfaReactionBus(maxCascadeDepth: 0),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'maxCascadeDepth')
              .having(
                (e) => e.message,
                'message',
                contains('at least one reaction hop'),
              ),
        ),
      );
    });
  });

  group('ZfaReactionBus registration', () {
    test('unregister removes a reaction from the graph', () async {
      final bus = ZfaReactionBus();
      final reaction = bus.onSuccess<int, String>((n, s) => 'next:$n$s');
      expect(bus.reactions, contains(reaction));

      bus.unregister(reaction);
      expect(bus.reactions, isEmpty);

      final result = await bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );
      expect(result.valueOrNull!.fired, hasLength(1));
    });

    test('default reaction ids never repeat after unregister', () {
      final bus = ZfaReactionBus();
      final first = bus.onSuccess<int, int>((n, _) => n);
      final second = bus.onSuccess<int, int>((n, _) => n);
      bus.unregister(first);
      final third = bus.onSuccess<int, int>((n, _) => n);

      expect(first.reactionId, 'reaction-0');
      expect(second.reactionId, 'reaction-1');
      expect(
        third.reactionId,
        'reaction-2',
        reason: 'a retired id is never reissued',
      );
    });
  });

  group('ZfaReactionBus report', () {
    test('a second-hop failure names both hops, the failed one and its '
        'intent', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => 'next:$n$s');
      final failure = AppFailure.storage(message: 'write rejected');

      final result = await bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async =>
            input is int ? _ok('$input') : _err(failure),
      );

      final report = result.valueOrNull!;
      expect(report.fired, hasLength(2), reason: 'both hops are named');
      expect(report.fired.first.intent, 1);
      expect(report.fired.first.output, '1');
      expect(report.fired.first.reactionId, isNull);
      expect(report.fired.last.reactionId, 'reaction-0');
      expect(report.fired.last.intent, 'next:11');
      expect(report.failedHop, same(report.fired.last));
      expect(report.failedIntent, 'next:11');
      expect(report.failure, same(failure));
      expect(report.output, isNull);
      expect(report.failedHop!.attempts, 1);
      expect(report.hasFailure, isTrue);
    });

    test('a root failure reports one hop with no reaction id', () async {
      final bus = ZfaReactionBus();
      final failure = AppFailure.notFound(message: 'missing');

      final result = await bus.run(
        1,
        ZfaContext.root(),
        handler: (_, _) async => _err(failure),
      );

      final report = result.valueOrNull!;
      expect(report.fired, hasLength(1));
      expect(report.fired.single.reactionId, isNull);
      expect(report.failedHop, same(report.fired.single));
      expect(report.failedIntent, 1);
      expect(report.failure, same(failure));
    });

    test('a successful chain reports its output and every hop', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((n, _) => n + 1);

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input == 0 ? 0 : 'done'),
      );

      final report = result.valueOrNull!;
      expect(report.output, 'done');
      expect(report.failure, isNull);
      expect(report.failedHop, isNull);
      expect(report.failedIntent, isNull);
      expect(report.fired, hasLength(2));
      expect(report.fired.last.reactionId, 'reaction-0');
      expect(report.hasFailure, isFalse);
    });

    test('the fired list is an unmodifiable snapshot', () async {
      final bus = ZfaReactionBus();
      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(
        () => report.fired.add(const ZfaReactionHop(intent: 0, attempts: 1)),
        throwsA(isA<UnsupportedError>()),
      );
    });

    test('a failing resolve is reported with the resolved intent', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (_, _) => throw AppFailure.policyDenied(
          message: 'toIntent refused',
          code: 'reaction.refused',
        ),
      );

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(report.failure!.code, 'reaction.refused');
      expect(report.failedIntent, 0);
      expect(report.failedHop, isNull);
      expect(report.fired, hasLength(1));
    });
  });

  group('ZfaReactionBus cascade guards', () {
    test('a hop records a telemetry span with its id, attempts and '
        'status', () async {
      final sink = RecordingTelemetrySink();
      final bus = ZfaReactionBus(telemetry: sink);
      bus.onSuccess<int, int>((n, _) => n + 1);

      await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => input == 0
            ? _ok(0)
            : _err(AppFailure.storage(message: 'hop failed')),
      );

      expect(sink.records, hasLength(2));
      final root = sink.records.first;
      expect(root.name, 'zfa.reaction.hop');
      expect(root.status, TelemetryStatus.ok);
      expect(root.attributes, containsPair('reactionId', null));
      expect(root.attributes, containsPair('attempts', 1));
      final hop = sink.records.last;
      expect(hop.name, 'zfa.reaction.hop');
      expect(hop.status, TelemetryStatus.error);
      expect(hop.attributes, containsPair('reactionId', 'reaction-0'));
      expect(hop.attributes, containsPair('attempts', 1));
    });

    test('a value-equal re-entry halts as a cycle, not a depth stop', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((n, _) => n);

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(report.failure!.code, 'reaction.cycle');
      expect(
        report.failure!.message,
        contains('Reaction cycle halted at reaction-0'),
      );
    });

    test('a retry-keyed loop stops at the reaction maxDepth, not a '
        'cycle', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        maxDepth: 2,
        retryKey: (_, output) => output,
      );

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(report.failure!.code, 'reaction.cycleDepth');
      expect(report.failure!.message, contains('maxDepth 2'));
      expect(report.fired, hasLength(3));
    });

    test('the chain depth guard halts at its own bound, not later', () async {
      final bus = ZfaReactionBus(maxCascadeDepth: 2);
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        maxDepth: 5,
        retryKey: (_, output) => output,
      );

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(report.failure!.code, 'reaction.cycleDepth');
      expect(report.failure!.message, contains('maxCascadeDepth 2'));
      expect(report.fired, hasLength(3));
    });
  });

  group('ZfaReactionBus retry policy', () {
    test(
      'a retryable failure is retried and the attempts are reported',
      () async {
        final clock = _AdvancingVirtualClock();
        final cancellation = CancellationToken();
        final bus = ZfaReactionBus();
        bus.onSuccess<int, int>(
          (n, _) => n + 1,
          retryPolicy: ZfaReactionRetryPolicy(
            maxAttempts: 3,
            backoff: (attempt) => Duration(seconds: attempt),
          ),
        );
        var calls = 0;

        final result = await bus.run(
          0,
          ZfaContext.root(clock: clock, cancellation: cancellation),
          handler: (input, _) async {
            calls++;
            if (input == 0) return _ok(0);
            if (calls <= 3) return _err(AppFailure.storage(message: 'busy'));
            return _ok('done');
          },
        );

        final report = result.valueOrNull!;
        expect(calls, 4, reason: 'root + two failed attempts + one success');
        expect(report.output, 'done');
        expect(report.fired.last.attempts, 3);
        expect(
          clock.elapsed,
          const Duration(seconds: 3),
          reason: 'the virtual clock waited out 1s + 2s of backoff',
        );
        expect(
          cancellation.cancelListenerCount,
          0,
          reason: 'a completed backoff detaches its abort listener',
        );
      },
    );

    test('a retryable failure with an expired deadline aborts instead of backing off (88)', () async {
      final clock = _AdvancingVirtualClock();
      final cancellation = CancellationToken();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: (attempt) => Duration(seconds: attempt),
        ),
      );
      var calls = 0;
      final result = await bus.run(
        0,
        ZfaContext.root(
          clock: clock,
          cancellation: cancellation,
          deadline: clock.now.add(const Duration(seconds: 1)),
        ),
        handler: (input, context) async {
          calls++;
          // Advance the CONTEXT clock past the deadline while the hop runs.
          await context.clock.sleep(const Duration(seconds: 30));
          // A retryable failure (StorageFailure is retryable).
          return _err(AppFailure.storage(message: 'busy'));
        },
      );
      // The deadline was crossed when the retry backoff would be scheduled,
      // so the hop ends with the typed abort — no wait, no retry: the
      // retryable failure is not retried and the backoff is not awaited.
      expect(calls, 1);
      final report = result.valueOrNull!;
      expect(
        report.failedHop,
        isNotNull,
        reason: 'the hop must be reported failed',
      );
      expect(
        report.failedHop!.attempts,
        1,
        reason: 'no retry past the deadline',
      );
    });

    test('a non-retryable failure is not retried', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: const ZfaReactionRetryPolicy(maxAttempts: 3),
      );
      var calls = 0;

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          if (input == 0) return _ok(0);
          return _err(AppFailure.notFound(message: 'missing'));
        },
      );

      expect(calls, 2);
      expect(result.valueOrNull!.failedHop!.attempts, 1);
    });

    test('a hop with no policy is not retried', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((n, _) => n + 1);
      var calls = 0;

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          if (input == 0) return _ok(0);
          return _err(AppFailure.storage(message: 'busy'));
        },
      );

      expect(calls, 2);
      expect(result.valueOrNull!.failedHop!.attempts, 1);
    });

    test('retries stop at maxAttempts', () async {
      final clock = _AdvancingVirtualClock();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 2,
          backoff: (attempt) => Duration(seconds: attempt),
        ),
      );
      var calls = 0;

      final result = await bus.run(
        0,
        ZfaContext.root(clock: clock),
        handler: (input, _) async {
          calls++;
          if (input == 0) return _ok(0);
          return _err(AppFailure.storage(message: 'still busy'));
        },
      );

      expect(calls, 3);
      expect(result.valueOrNull!.failedHop!.attempts, 2);
      expect(
        clock.elapsed,
        const Duration(seconds: 1),
        reason: 'only the wait between the two attempts is scheduled',
      );
    });

    test('a retry policy must allow at least one attempt', () {
      final bus = ZfaReactionBus();

      expect(
        () => bus.onSuccess<int, int>(
          (n, _) => n + 1,
          retryPolicy: const ZfaReactionRetryPolicy(maxAttempts: 0),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'retryPolicy.maxAttempts',
          ),
        ),
      );
    });

    test('a reaction maxDepth must allow at least one hop', () {
      final bus = ZfaReactionBus();

      expect(
        () => bus.onSuccess<int, int>((n, _) => n + 1, maxDepth: 0),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'maxDepth')
              .having(
                (e) => e.message,
                'message',
                contains('at least one reaction hop'),
              ),
        ),
      );
    });

    test('delayFor answers nothing before the first attempt', () {
      final policy = ZfaReactionRetryPolicy(
        maxAttempts: 2,
        backoff: (attempt) => Duration(seconds: attempt),
      );

      expect(policy.delayFor(0), Duration.zero);
      expect(policy.delayFor(1), const Duration(seconds: 1));
      expect(
        const ZfaReactionRetryPolicy(maxAttempts: 1).delayFor(2),
        Duration.zero,
        reason: 'the default backoff schedules no wait',
      );
    });

    test('a backoff aborts when the context is cancelled', () async {
      final clock = _HangingClock(DateTime.utc(2026));
      final cancellation = CancellationToken();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: const ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: _fiveMinutes,
        ),
      );
      var failed = false;

      final resultFuture = bus.run(
        0,
        ZfaContext.root(clock: clock, cancellation: cancellation),
        handler: (input, _) async {
          if (input == 0) return _ok(0);
          if (!failed) {
            failed = true;
            return _err(AppFailure.storage(message: 'busy'));
          }
          return _ok('unreachable');
        },
      );

      await clock.sleepStarted;
      cancellation.cancel('user left');

      var settled = false;
      unawaited(resultFuture.then((_) => settled = true));
      await pumpEventQueue();
      expect(settled, isTrue, reason: 'the backoff must abort on cancellation');

      final result = await resultFuture;
      expect(result.valueOrNull!.hasFailure, isTrue);
    });

    test('a retry aborts with the typed abort when the backoff crosses the '
        'deadline', () async {
      final clock = _TestClock();
      final bus = ZfaReactionBus();
      var advanced = false;
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: (attempt) {
            // delayFor runs before the line-85 deadline check; crossing the
            // deadline here makes the retry hop end on the typed abort
            // instead of scheduling a backoff wait or a second attempt.
            if (!advanced) {
              advanced = true;
              clock.advance(const Duration(seconds: 2));
            }
            return Duration.zero;
          },
        ),
      );
      final deadline = clock.now.add(const Duration(seconds: 1));
      var calls = 0;

      final result = await bus.run(
        0,
        ZfaContext.root(clock: clock, deadline: deadline),
        handler: (input, _) async {
          calls++;
          if (input == 0) return _ok(0);
          if (calls <= 3) return _err(AppFailure.storage(message: 'busy'));
          return _ok('done');
        },
      );

      expect(advanced, isTrue, reason: 'the backoff should cross the deadline');
      expect(
        result.valueOrNull!.hasFailure,
        isTrue,
        reason: 'the crossed deadline ends the hop on the typed abort',
      );
      expect(
        result.valueOrNull!.output,
        isNot('done'),
        reason: 'the run aborts instead of completing',
      );
    });

    test('cancelling during retry backoff breaks at one attempt', () async {
      final clock = _HangingClock(DateTime.utc(2026));
      final cancellation = CancellationToken();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: const ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: _fiveMinutes,
        ),
      );
      var handlerCalls = 0;
      var failingCalls = 0;

      final resultFuture = bus.run(
        0,
        ZfaContext.root(clock: clock, cancellation: cancellation),
        handler: (input, _) async {
          handlerCalls++;
          if (input != 0) failingCalls++;
          if (input == 0) return _ok(0);
          return _err(AppFailure.storage(message: 'busy'));
        },
      );

      await clock.sleepStarted;
      cancellation.cancel('user left');

      final result = await resultFuture;
      final hop = result.valueOrNull!.failedHop;
      expect(
        failingCalls,
        1,
        reason: 'no re-dispatch of the failing hop may run after the backoff was aborted',
      );
      expect(
        handlerCalls,
        2,
        reason: 'only the successful hop and the single failed attempt ran',
      );
      expect(hop, isNotNull, reason: 'the chain must end in a failed hop');
      expect(
        hop!.attempts,
        1,
        reason: 'the aborted backoff must not count a second attempt',
      );
      expect(
        hop.failure,
        isA<CancelledFailure>(),
        reason:
            'the hop reports the cancellation, not a retryable storage failure',
      );
    });
  });

  group('ZfaReactionBus dead letter', () {
    test('a dead letter requires an intent codec', () {
      final bus = ZfaReactionBus();

      expect(
        bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async => _ok(input),
          deadLetter: InMemoryReactionDeadLetter(),
        ),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'intentCodec'),
        ),
      );
    });

    test('a hop that fails for good is written once with its intent', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => 'next');
      final failure = AppFailure.storage(message: 'lost');

      await bus.run(
        1,
        ZfaContext.root(),
        deadLetter: deadLetter,
        intentCodec: _AnyCodec(),
        handler: (input, _) async =>
            input is int ? _ok('$input') : _err(failure),
      );

      final entries = await deadLetter.readAll();
      expect(entries, hasLength(1));
      expect(entries.single.entryId, 'dead-letter-0');
      expect(entries.single.intentName, 'String');
      expect(entries.single.intent, 'next');
      expect(entries.single.failure, same(failure));
      expect(entries.single.reactionId, 'reaction-0');
      expect(entries.single.attempts, 1);
    });

    test('the entry records the attempts a retried hop made', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: const ZfaReactionRetryPolicy(maxAttempts: 2),
      );

      await bus.run(
        0,
        ZfaContext.root(),
        deadLetter: deadLetter,
        intentCodec: _AnyCodec(),
        handler: (input, _) async =>
            input == 0 ? _ok(0) : _err(AppFailure.storage(message: 'busy')),
      );

      final entries = await deadLetter.readAll();
      expect(entries, hasLength(1), reason: 'written once, not per attempt');
      expect(entries.single.attempts, 2);
    });

    test('a successful chain writes nothing', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final bus = ZfaReactionBus();

      await bus.run(
        1,
        ZfaContext.root(),
        deadLetter: deadLetter,
        intentCodec: _AnyCodec(),
        handler: (input, _) async => _ok(input),
      );

      expect(await deadLetter.readAll(), isEmpty);
    });

    test(
      'a throwing dead letter write is contained on the result channel',
      () async {
        final bus = ZfaReactionBus();
        bus.onSuccess<int, String>((n, s) => 'next');

        final result = await bus.run(
          1,
          ZfaContext.root(),
          deadLetter: _ThrowingDeadLetter(),
          intentCodec: _AnyCodec(),
          handler: (input, _) async => input is int
              ? _ok('$input')
              : _err(AppFailure.storage(message: 'lost')),
        );

        expect(result.isErr, isTrue);
        expect(result.errorOrNull!.message, contains('dead letter disk full'));
      },
    );

    test('remove drops exactly the named entry', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final first = await deadLetter.write(
        ZfaReactionDeadLetterEntry(
          intentName: 'Intent',
          intent: 1,
          failure: AppFailure.storage(message: 'a'),
        ),
      );
      final second = await deadLetter.write(
        ZfaReactionDeadLetterEntry(
          intentName: 'Intent',
          intent: 2,
          failure: AppFailure.storage(message: 'b'),
        ),
      );

      await deadLetter.remove(first);

      final entries = await deadLetter.readAll();
      expect(entries, hasLength(1));
      expect(entries.single.entryId, second);
      expect(
        () => entries.add(entries.single),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('ZfaReactionBus pause / buffering (#291)', () {
    test('pause is readable and idempotent, resume unpauses', () {
      final bus = ZfaReactionBus();
      expect(bus.isPaused, isFalse);

      bus.pause();
      expect(bus.isPaused, isTrue);
      bus.pause();
      expect(bus.isPaused, isTrue);

      bus.resume();
      expect(bus.isPaused, isFalse);
      bus.resume();
      expect(bus.isPaused, isFalse);
    });

    test(
      'a paused bus buffers runs FIFO without invoking the handler',
      () async {
        final bus = ZfaReactionBus();
        final handled = <int>[];
        bus.pause();

        // The await in the first run is load-bearing: without it the handlers
        // record synchronously and a parallel flush would still read [1, 2].
        // With it, only a serialized drain keeps the order.
        final first = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async {
            if (input == 1) {
              await Future<void>.delayed(const Duration(milliseconds: 20));
            }
            handled.add(input! as int);
            return _ok(input);
          },
        );
        final second = bus.run(
          2,
          ZfaContext.root(),
          handler: (input, _) async {
            handled.add(input! as int);
            return _ok(input);
          },
        );

        await Future<void>.delayed(Duration.zero);
        expect(handled, isEmpty, reason: 'no handler while paused');

        bus.resume();
        final reports = await Future.wait(
          <Future<Result<ZfaReactionRun, AppFailure>>>[first, second],
        ).timeout(const Duration(seconds: 5));

        expect(handled, <int>[1, 2], reason: 'flushed in FIFO order');
        expect(reports.map((report) => report.valueOrNull!.output), <Object?>[
          1,
          2,
        ]);
      },
    );

    test(
      'a run issued right after resume joins the back of the queue',
      () async {
        final bus = ZfaReactionBus();
        final handled = <int>[];
        bus.pause();

        final first = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            handled.add(input! as int);
            return _ok(input);
          },
        );
        bus.resume();
        expect(bus.isPaused, isTrue, reason: 'paused until the drain is done');
        final second = bus.run(
          2,
          ZfaContext.root(),
          handler: (input, _) async {
            handled.add(input! as int);
            return _ok(input);
          },
        );

        await Future.wait(<Future<Result<ZfaReactionRun, AppFailure>>>[
          first,
          second,
        ]).timeout(const Duration(seconds: 5));

        expect(handled, <int>[1, 2], reason: 'the drain owns the queue');
        expect(bus.isPaused, isFalse, reason: 'an empty buffer ends the pause');
      },
    );

    test('resume flushes each buffered run exactly once', () async {
      final bus = ZfaReactionBus();
      var calls = 0;
      bus.pause();

      final pending = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return _ok(input);
        },
      );

      bus.resume();
      await pending.timeout(const Duration(seconds: 5));
      bus.resume();
      await Future<void>.delayed(Duration.zero);

      expect(calls, 1, reason: 'the buffer is emptied by the flush');
    });

    test(
      'clearBuffer discards buffered runs and their handlers never run',
      () async {
        final bus = ZfaReactionBus();
        var calls = 0;
        bus.pause();

        final pending = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async {
            calls++;
            return _ok(input);
          },
        );
        bus.clearBuffer();

        final result = await pending.timeout(const Duration(seconds: 5));
        expect(result.errorOrNull!.code, 'reaction.bufferCleared');
        expect(calls, 0);

        bus.resume();
        await Future<void>.delayed(Duration.zero);
        expect(calls, 0, reason: 'a discarded run is never flushed');
      },
    );

    test(
      'clearBuffer after resume discards what the drain has not started',
      () async {
        final bus = ZfaReactionBus();
        final handled = <int>[];
        bus.pause();

        final first = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            handled.add(input! as int);
            return _ok(input);
          },
        );
        final second = bus.run(
          2,
          ZfaContext.root(),
          handler: (input, _) async {
            handled.add(input! as int);
            return _ok(input);
          },
        );

        bus.resume();
        // The first run is already in flight; only the queued remainder can be
        // discarded, and it completes its caller with the typed failure.
        bus.clearBuffer();

        final results = await Future.wait(
          <Future<Result<ZfaReactionRun, AppFailure>>>[first, second],
        ).timeout(const Duration(seconds: 5));

        expect(handled, <int>[
          1,
        ], reason: 'the in-flight run is not discardable');
        expect(results[0].valueOrNull, isNotNull);
        expect(results[1].errorOrNull!.code, 'reaction.bufferCleared');

        // With nothing buffered any more, a clear is a no-op.
        expect(bus.clearBuffer, returnsNormally);
      },
    );

    test(
      'overflow discards the oldest buffered run with its own code',
      () async {
        final bus = ZfaReactionBus(maxBufferedRuns: 2);
        bus.pause();

        Future<Result<ZfaReactionRun, AppFailure>> hold(int intent) => bus.run(
          intent,
          ZfaContext.root(),
          handler: (input, _) async => _ok(input),
        );

        final first = hold(1);
        final second = hold(2);
        final third = hold(3);

        // The buffer holds two: the third run evicts the first, whose caller is
        // told it was an overflow, not a teardown.
        final overflowed = await first.timeout(const Duration(seconds: 5));
        expect(overflowed.errorOrNull!.code, 'reaction.bufferOverflow');

        bus.resume();
        final kept = await Future.wait(
          <Future<Result<ZfaReactionRun, AppFailure>>>[second, third],
        ).timeout(const Duration(seconds: 5));
        expect(kept.every((result) => result.valueOrNull != null), isTrue);
      },
    );

    test(
      'a buffered run that throws completes with a normalized failure',
      () async {
        final bus = ZfaReactionBus();
        bus.pause();

        final pending = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async => throw StateError('boom'),
        );
        bus.resume();

        // A raw throw from a handler lands on the typed result channel: the run
        // reports an UnexpectedFailure instead of escaping as an async error.
        final result = await pending.timeout(const Duration(seconds: 5));
        expect(result, isA<Ok<ZfaReactionRun, AppFailure>>());
        final run = (result as Ok<ZfaReactionRun, AppFailure>).value;
        expect(run.hasFailure, isTrue);
        expect(run.failure, isA<UnexpectedFailure>());
      },
    );

    test('an unpaused bus dispatches without buffering', () async {
      final bus = ZfaReactionBus();
      var calls = 0;

      final pending = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          calls++;
          return _ok(input);
        },
      );
      // Synchronous: the handler already ran before any await. A bus that
      // buffered here would leave `calls` at 0 and the await below hanging.
      expect(calls, 1);
      await pending.timeout(const Duration(seconds: 5));
    });

    test('a bus requires room for at least one buffered run', () {
      // A zero bound would discard every run the moment it was buffered.
      expect(
        () => ZfaReactionBus(maxBufferedRuns: 0),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'maxBufferedRuns'),
        ),
      );
    });

    test('a buffered run rejected on dispatch completes its caller with '
        'the error', () async {
      final bus = ZfaReactionBus();
      bus.pause();

      // No intent codec beside a dead letter: `_runNow` rejects the run with an
      // ArgumentError before dispatching. Held in the buffer, that rejection is
      // delivered to the caller by the flush instead of escaping the drain.
      final pending = bus.run(
        1,
        ZfaContext.root(),
        deadLetter: InMemoryReactionDeadLetter(),
        handler: (input, _) async => _ok(input),
      );
      final expectation = expectLater(pending, throwsA(isA<ArgumentError>()));

      bus.resume();
      await expectation;
      expect(bus.isPaused, isFalse, reason: 'the drain survived the rejection');
    });

    test('unregister stops a reaction from firing', () async {
      final bus = ZfaReactionBus();
      final reaction = bus.onSuccess<int, int>((n, _) => n + 1);
      expect(bus.reactions, contains(reaction));

      bus.unregister(reaction);
      expect(bus.reactions, isEmpty);
      // Removing it twice is a no-op, never a throw.
      bus.unregister(reaction);

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );
      expect(
        result.valueOrNull!.fired,
        hasLength(1),
        reason: 'the unregistered reaction never fired',
      );
    });

    test('an unpaused bus dispatches immediately', () async {
      final bus = ZfaReactionBus();
      var calls = 0;

      // The timeout is load-bearing: a bus that wrongly buffered this run
      // would hang the await forever, and a hung mutant is graded "not
      // killed" by the gate. Failing in seconds turns it into a kill.
      final result = await bus
          .run(
            1,
            ZfaContext.root(),
            handler: (input, _) async {
              calls++;
              return _ok(input);
            },
          )
          .timeout(const Duration(seconds: 5));

      expect(calls, 1);
      expect(result.valueOrNull!.output, 1);
    });

    test('a resume during a drain does not start a second drain', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final events = <String>[];

      final first = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          events.add('start:1');
          await Future<void>.delayed(const Duration(milliseconds: 30));
          events.add('end:1');
          return _ok(input);
        },
      );
      final second = bus.run(
        2,
        ZfaContext.root(),
        handler: (input, _) async {
          events.add('start:2');
          events.add('end:2');
          return _ok(input);
        },
      );

      bus.resume();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(events, <String>['start:1'], reason: 'the first run is in flight');

      // Re-entrant resume: the drain is already running and the buffer is not
      // empty. It must be a no-op, not a second concurrent drain that would
      // dispatch the buffered run while the first is still awaiting.
      bus.resume();

      await Future.wait(<Future<Result<ZfaReactionRun, AppFailure>>>[
        first,
        second,
      ]).timeout(const Duration(seconds: 5));
      expect(events, <String>['start:1', 'end:1', 'start:2', 'end:2']);
    });

    test(
      'the buffer holds exactly maxBufferedRuns before overflowing',
      () async {
        final bus = ZfaReactionBus(maxBufferedRuns: 2);
        bus.pause();

        Future<Result<ZfaReactionRun, AppFailure>> hold(int intent) => bus.run(
          intent,
          ZfaContext.root(),
          handler: (input, _) async => _ok(input),
        );

        final first = hold(1);
        final second = hold(2);
        // Two fit: the check is `would exceed`, never `at capacity`.
        var settled = false;
        final firstProbe = first.then((_) => settled = true);
        final secondProbe = second.then((_) => settled = true);
        await Future<void>.delayed(Duration.zero);
        expect(settled, isFalse, reason: 'nothing was discarded');

        bus.resume();
        final kept = await Future.wait(
          <Future<Result<ZfaReactionRun, AppFailure>>>[first, second],
        ).timeout(const Duration(seconds: 5));
        await firstProbe;
        await secondProbe;
        expect(settled, isTrue);
        expect(kept.every((result) => result.valueOrNull != null), isTrue);
      },
    );
  });

  group('ZfaReactionBufferEntry', () {
    test('flush forwards a dispatch error to the caller', () async {
      final entry = ZfaReactionBufferEntry(
        () async => throw StateError('dispatch boom'),
      );

      final expectation = expectLater(
        entry.future.timeout(const Duration(seconds: 5)),
        throwsA(isA<StateError>()),
      );
      await entry.flush().timeout(const Duration(seconds: 5));
      await expectation;
    });
  });

  group('ZfaReactionBus drainAndClose', () {
    test('flushes buffered runs, then refuses new ones', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final ran = <Object?>[];
      final first = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          ran.add(input);
          return _ok(input);
        },
      );
      final second = bus.run(
        2,
        ZfaContext.root(),
        handler: (input, _) async {
          ran.add(input);
          return _ok(input);
        },
      );
      expect(ran, isEmpty, reason: 'a paused bus invokes no handler');

      expect(
        await bus.drainAndClose(const Duration(seconds: 5)),
        ZfaDrainOutcome.drained,
      );
      expect(ran, <Object?>[1, 2], reason: 'the buffer flushes in FIFO order');
      expect((await first).isOk, isTrue);
      expect((await second).isOk, isTrue);

      final refused = await bus.run(
        3,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );
      expect(refused.isErr, isTrue);
      expect(refused.errorOrNull!.code, 'reaction.bus.closed');
    });

    test('an idle bus drains at once', () async {
      final bus = ZfaReactionBus();
      expect(await bus.drainAndClose(Duration.zero), ZfaDrainOutcome.drained);
    });

    test(
      'a handler outliving the budget times out and discards the rest',
      () async {
        final bus = ZfaReactionBus();
        final release = Completer<void>();
        final ran = <Object?>[];
        bus.pause();
        final running = bus.run(
          1,
          ZfaContext.root(),
          handler: (input, _) async {
            ran.add(input);
            await release.future;
            return _ok(input);
          },
        );
        final buffered = bus.run(
          2,
          ZfaContext.root(),
          handler: (input, _) async {
            ran.add(input);
            return _ok(input);
          },
        );

        expect(
          await bus.drainAndClose(const Duration(milliseconds: 20)),
          ZfaDrainOutcome.timedOut,
        );
        expect(ran, <Object?>[1], reason: 'the buffered run was discarded');
        expect((await buffered).errorOrNull!.code, 'reaction.bufferCleared');

        release.complete();
        await running;
      },
    );

    test('waits for a direct run that bypassed the buffer', () async {
      final bus = ZfaReactionBus();
      final release = Completer<void>();
      final started = Completer<void>();
      final running = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          started.complete();
          await release.future;
          return _ok(input);
        },
      );
      await started.future;

      var drained = false;
      final closing = bus.drainAndClose(const Duration(seconds: 5)).then((
        outcome,
      ) {
        drained = true;
        return outcome;
      });
      await Future<void>.delayed(Duration.zero);
      expect(drained, isFalse, reason: 'the direct run still holds the bus');

      release.complete();
      expect(await closing, ZfaDrainOutcome.drained);
      expect((await running).isOk, isTrue);
    });

    test('joins a drain already started by resume', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final release = Completer<void>();
      final started = Completer<void>();
      final running = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          started.complete();
          await release.future;
          return _ok(input);
        },
      );

      // resume() starts a drain with no completer of its own; drainAndClose
      // must mint one and wait on it instead of starting a second drain.
      bus.resume();
      await started.future;

      final closing = bus.drainAndClose(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      release.complete();

      expect(await closing, ZfaDrainOutcome.drained);
      expect((await running).isOk, isTrue);
    });

    test('a pause mid-drain does not strand buffered callers', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final ran = <Object?>[];
      final first = bus.run(
        1,
        ZfaContext.root(),
        handler: (input, _) async {
          ran.add(input);
          bus.pause();
          return _ok(input);
        },
      );
      final second = bus.run(
        2,
        ZfaContext.root(),
        handler: (input, _) async {
          ran.add(input);
          return _ok(input);
        },
      );

      expect(
        await bus.drainAndClose(const Duration(seconds: 5)),
        ZfaDrainOutcome.drained,
      );
      expect(ran, <Object?>[1, 2]);
      expect((await first).isOk, isTrue);
      expect((await second).isOk, isTrue);
    });
  });

  group('ZfaReactionBus #692 regressions', () {
    test('a throwing backoff ends the hop with the backoff failure, not an '
        'uncaught error', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: (attempt) =>
              throw AppFailure.storage(message: 'backoff boom'),
        ),
      );

      // Before the guard this threw out of `bus.run`; now the hop reports it.
      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async {
          if (input == 0) {
            return _ok(0); // root hop succeeds, fires the reaction
          }
          // The retried hop sits under the reaction's retryPolicy, so the
          // backoff is the guarded/clamped one (not the unpolicy'd root hop).
          return _err(AppFailure.storage(message: 'busy'));
        },
      );

      final report = result.valueOrNull!;
      expect(report.hasFailure, isTrue);
      expect(report.failure?.message, contains('backoff boom'));
      expect(report.failedHop, isNotNull);
    });

    test('a backoff is clamped to the remaining deadline and does not '
        'overshoot it', () async {
      final clock = _AdvancingVirtualClock();
      final deadline = clock.now.add(const Duration(milliseconds: 100));
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: (attempt) => const Duration(seconds: 5),
        ),
      );

      final result = await bus.run(
        0,
        ZfaContext.root(clock: clock, deadline: deadline),
        handler: (input, _) async {
          if (input == 0) {
            return _ok(0); // root hop succeeds, fires the reaction
          }
          // The retried hop sits under the reaction's retryPolicy and the
          // context deadline, so the backoff is the clamped one.
          return _err(AppFailure.storage(message: 'busy'));
        },
      );

      final report = result.valueOrNull!;
      expect(
        report.failure,
        isA<TimeoutFailure>(),
        reason:
            'the clamped wait ends at the deadline, not after the 5s backoff',
      );
      expect(
        clock.elapsed,
        lessThanOrEqualTo(const Duration(milliseconds: 100)),
        reason: 'the backoff never oversteps the deadline',
      );
    });

    test('an already-expired deadline ends a retried hop with the abort '
        'failure instead of scheduling a wait', () async {
      final clock = _AdvancingVirtualClock();
      final deadline = clock.now.add(const Duration(milliseconds: 100));
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>(
        (n, _) => n + 1,
        retryPolicy: ZfaReactionRetryPolicy(
          maxAttempts: 3,
          backoff: (attempt) => const Duration(seconds: 5),
        ),
      );

      final result = await bus.run(
        0,
        ZfaContext.root(clock: clock, deadline: deadline),
        handler: (input, context) async {
          if (input == 0) {
            return _ok(0); // root hop succeeds, fires the reaction
          }
          // The retried hop returns after the deadline has already passed,
          // so the retry gate must answer the abort failure without
          // scheduling the backoff wait.
          await context.clock.sleep(const Duration(milliseconds: 100));
          return _err(AppFailure.storage(message: 'busy'));
        },
      );

      final report = result.valueOrNull!;
      expect(report.failure, isA<TimeoutFailure>());
      expect(
        clock.elapsed,
        const Duration(milliseconds: 100),
        reason: 'no backoff wait is scheduled past the expired deadline',
      );
    });

    test('a cancelled hop is not dead-lettered', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final bus = ZfaReactionBus();
      bus.onSuccess<int, String>((n, s) => 'next');

      final result = await bus.run(
        1,
        ZfaContext.root(),
        deadLetter: deadLetter,
        intentCodec: _AnyCodec(),
        handler: (input, _) async => input is int
            ? _ok('$input')
            : _err(AppFailure.cancelled(message: 'stopped')),
      );

      expect(result.valueOrNull!.failure, isA<CancelledFailure>());
      expect(
        await deadLetter.readAll(),
        isEmpty,
        reason: 'a cancelled hop is not dead-lettered',
      );
    });

    test('a paused bus returns an already-aborted run instead of buffering '
        'it', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final cancellation = CancellationToken();
      final context = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('caller gone');
      var handled = 0;

      final pending = bus
          .run(
            1,
            context,
            handler: (input, _) async {
              handled++;
              return _ok(input);
            },
          )
          .timeout(const Duration(seconds: 2));

      final result = await pending;
      expect(
        result.isErr,
        isTrue,
        reason: 'returns immediately with the abort, it does not buffer',
      );
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(handled, 0, reason: 'an aborted run is never dispatched');
    });

    test('a buffered run is dropped when its context is cancelled', () async {
      final bus = ZfaReactionBus();
      bus.pause();
      final cancellation = CancellationToken();
      final context = ZfaContext.root(cancellation: cancellation);
      var handled = 0;

      final pending = bus.run(
        1,
        context,
        handler: (input, _) async {
          handled++;
          return _ok(input);
        },
      );

      cancellation.cancel('superseded');
      final result = await pending.timeout(const Duration(seconds: 2));

      expect(
        result.isErr,
        isTrue,
        reason: 'the buffered run is dropped, not left hanging',
      );
      expect(result.errorOrNull!.code, 'reaction.cancelled');
      expect(
        handled,
        0,
        reason: 'a cancelled buffered run is never dispatched',
      );

      bus.resume();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(handled, 0, reason: 'the dropped run is not flushed on resume');
    });

    test(
      'concurrent drainAndClose calls share one drain and one outcome',
      () async {
        final bus = ZfaReactionBus();
        bus.pause();
        final ran = <Object?>[];
        unawaited(
          bus.run(
            1,
            ZfaContext.root(),
            handler: (input, _) async {
              ran.add(input);
              await Future<void>.delayed(const Duration(milliseconds: 400));
              return _ok(input);
            },
          ),
        );

        // The long call owns the drain (and the memo); the short call must join
        // it instead of applying its own 100ms budget and clearing a drain it
        // does not own.
        final long = bus.drainAndClose(const Duration(seconds: 5));
        final short = bus.drainAndClose(const Duration(milliseconds: 100));

        expect(await long, ZfaDrainOutcome.drained);
        expect(
          await short,
          ZfaDrainOutcome.drained,
          reason: 'joins the shared drain, not its own short budget',
        );
        expect(ran, <Object?>[
          1,
        ], reason: 'the buffered run was dispatched once');
      },
    );
  });
}
