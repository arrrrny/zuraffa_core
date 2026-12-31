import 'dart:async';

import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase, ZfaReplayDeclaringIntent {
  const _Intent(this.id);

  final String id;

  @override
  bool get replaySafe => true;
}

/// A use case whose `execute` throws a raw exception — the "runner throws"
/// the supervisor must bound onto the Result channel. The base `call` does
/// not catch a raw `Object`, so it propagates to the supervisor.
base class _ThrowingUseCase extends ZfaUseCase<_Intent, int> {
  _ThrowingUseCase(this.onCall);

  final Completer<void>? onCall;
  int invocations = 0;

  @override
  Future<int> execute(_Intent intent, ZfaContext ctx) async {
    invocations++;
    if (onCall != null) await onCall!.future;
    throw StateError('use case exploded for ${intent.id}');
  }
}

/// A use case that fails typed on the first call (leaving its journal record
/// pending) and throws raw on every later call (the recovery replay), so a
/// single registration exercises the recover boundary.
base class _FailingThenThrowingUseCase extends ZfaUseCase<_Intent, int> {
  _FailingThenThrowingUseCase(this.onCall);

  final Completer<void>? onCall;
  int invocations = 0;

  @override
  Future<int> execute(_Intent intent, ZfaContext ctx) async {
    invocations++;
    if (onCall != null) await onCall!.future;
    if (invocations == 1) {
      throw NetworkFailure.fromTrusted(message: 'intentional failure');
    }
    throw StateError('replay exploded for ${intent.id}');
  }
}

/// A use case that fails typed on the first call (leaving its journal record
/// pending) and then, after [delay], throws raw on every later call (the
/// recovery replay), so a single registration exercises the recover boundary.
base class _SlowThrowingUseCase extends ZfaUseCase<_Intent, int> {
  _SlowThrowingUseCase(this.delay);

  final Duration delay;
  int invocations = 0;

  @override
  Future<int> execute(_Intent intent, ZfaContext ctx) async {
    invocations++;
    if (invocations == 1) {
      throw NetworkFailure.fromTrusted(message: 'intentional failure');
    }
    await Future<void>.delayed(delay);
    throw StateError('slow replay exploded for ${intent.id}');
  }
}

void main() {
  group('ZfaSupervisor bounds the dispatch/recover Result channel', () {
    late InMemoryJournalStorage journalStorage;
    late ZfaIntentRegistry registry;
    late ZfaSupervisor supervisor;
    late ZfaVirtualClock clock;
    late ZfaContext context;

    setUp(() {
      journalStorage = InMemoryJournalStorage();
      registry = ZfaIntentRegistry();
      supervisor = ZfaSupervisor(storage: journalStorage, registry: registry);
      clock = ZfaVirtualClock(7);
      context = ZfaContext.root(clock: clock);
    });

    test('dispatch returns an Err when the use case throws raw', () async {
      supervisor.registerUseCase<_Intent, int>(
        intentName: 'boom',
        decodeIntent: (wire) => _Intent(wire['id']! as String),
        useCase: _ThrowingUseCase(null),
      );

      // A rejected future from the old code would make this await throw,
      // failing the test before any assertion — that is the bug.
      final outcome = await supervisor.dispatch('boom', {'id': 'i'}, context);

      expect(
        outcome.isErr,
        isTrue,
        reason:
            'a raw throw inside the use case must normalize onto the '
            'Result channel',
      );
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test(
      'recover returns an Err when replaying a pending record throws',
      () async {
        // First call fails typed (leaves the record pending); the replay
        // call throws raw, so the recovery must bound that throw.
        final replay = _FailingThenThrowingUseCase(null);
        supervisor.registerUseCase<_Intent, int>(
          intentName: 'pending',
          decodeIntent: (wire) => _Intent(wire['id']! as String),
          useCase: replay,
        );
        await supervisor.dispatch('pending', {'id': 'p'}, context);
        expect(replay.invocations, 1);

        final outcome = await supervisor.recover(context);

        expect(
          outcome.isErr,
          isTrue,
          reason:
              'a throw during recovery must normalize onto the Result '
              'channel',
        );
        expect(outcome.errorOrNull, isA<AppFailure>());
        expect(replay.invocations, 2, reason: 'the record was replayed');
      },
    );

    test('recover after drainAndClose refuses and replays nothing', () async {
      final useCase = _FailingThenThrowingUseCase(null);
      supervisor.registerUseCase<_Intent, int>(
        intentName: 'pending',
        decodeIntent: (wire) => _Intent(wire['id']! as String),
        useCase: useCase,
      );
      // One pending record (the first call failed typed, not committed).
      await supervisor.dispatch('pending', {'id': 'p'}, context);
      expect(useCase.invocations, 1);

      await supervisor.drainAndClose(const Duration(seconds: 1));

      final outcome = await supervisor.recover(context);

      expect(
        outcome.isErr,
        isTrue,
        reason: 'a closed supervisor refuses recovery',
      );
      expect(
        outcome.errorOrNull?.code,
        'supervisor.closed',
        reason: 'the refusal is the typed closed failure',
      );
      expect(
        useCase.invocations,
        1,
        reason: 'the closed recover must not replay the pending record',
      );
    });

    test('drainAndClose waits for an in-flight recover', () async {
      // The replay (the recover) takes ~600ms to throw, so a drain that
      // waits for it must complete AFTER the recover; one that does not
      // track it completes first (issue #691).
      final replay = _SlowThrowingUseCase(const Duration(milliseconds: 600));
      supervisor.registerUseCase<_Intent, int>(
        intentName: 'pending',
        decodeIntent: (wire) => _Intent(wire['id']! as String),
        useCase: replay,
      );
      await supervisor.dispatch('pending', {'id': 'p'}, context);
      expect(replay.invocations, 1);

      final completions = <String, int>{};
      int mark() => DateTime.now().millisecondsSinceEpoch;
      final recovering = supervisor.recover(context);
      final drainFuture = supervisor.drainAndClose(const Duration(seconds: 10));
      unawaited(
        recovering.then(
          (_) => completions['recover'] = mark(),
          onError: (_) => completions['recover'] = mark(),
        ),
      );
      unawaited(drainFuture.then((_) => completions['drain'] = mark()));

      final outcome = await recovering.timeout(const Duration(seconds: 10));
      expect(outcome.isErr, isTrue);
      expect(replay.invocations, 2);
      final drainOutcome = await drainFuture.timeout(
        const Duration(seconds: 10),
      );
      expect(drainOutcome, ZfaDrainOutcome.drained);
      expect(
        completions['drain']! >= completions['recover']!,
        isTrue,
        reason: 'the drain must wait for the tracked in-flight recover',
      );
    });
  });
}
