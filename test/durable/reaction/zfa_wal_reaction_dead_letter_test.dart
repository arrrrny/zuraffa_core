import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A test intent and its codec, so the arbitrary reaction intent survives the
/// dead letter's wire round trip without a codegen step.
final class _Intent {
  const _Intent(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _Intent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Intent($id)';
}

final class _IntentCodec implements ZfaReactionIntentCodec {
  @override
  String intentName(Object? intent) => 'Intent';

  @override
  Map<String, Object?> encode(Object? intent) => <String, Object?>{
    'id': (intent! as _Intent).id,
  };

  @override
  Object? decode(String intentName, Map<String, Object?> wire) =>
      _Intent(wire['id']! as String);
}

/// A test-only replayable intent standing in for a generated `@ZorphyIntent`
/// leaf, with the repo's doubles so the supervisor can replay it — the same
/// shape `zfa_wal_test.dart` uses.
final class _ReplayIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZfaReplayDeclaringIntent {
  const _ReplayIntent(this.id);

  final String id;

  @override
  bool get replaySafe => true;

  @override
  bool operator ==(Object other) => other is _ReplayIntent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_ReplayIntent($id)';
}

/// A use case that always succeeds, so a journal replay can be observed.
final class _OkUseCase extends ZfaUseCase<_ReplayIntent, String> {
  @override
  Future<String> execute(_ReplayIntent intent, ZfaContext ctx) async =>
      'ok:${intent.id}';
}

ZfaReactionDeadLetterEntry _entry({
  Object? intent = const _Intent('a'),
  AppFailure? failure,
  String? reactionId = 'reaction-0',
  int attempts = 2,
}) => ZfaReactionDeadLetterEntry(
  intentName: 'Intent',
  intent: intent,
  failure: failure ?? AppFailure.storage(message: 'disk'),
  reactionId: reactionId,
  attempts: attempts,
);

void main() {
  group('ZfaWalReactionDeadLetter', () {
    test('a written entry round-trips through the journal', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      final failure = AppFailure.storage(message: 'disk');

      final entryId = await deadLetter.write(_entry(failure: failure));

      final records = await journal.readUncommitted();
      expect(records, hasLength(1));
      expect(
        records.single.intentName,
        ZfaWalReactionDeadLetter.recordIntentName,
      );
      expect(records.single.replaySafe, isTrue);
      final entries = await deadLetter.readAll();
      expect(entries, hasLength(1));
      expect(entries.single.entryId, entryId);
      expect(entries.single.intentName, 'Intent');
      expect(entries.single.intent, const _Intent('a'));
      expect(entries.single.failure, failure);
      expect(entries.single.reactionId, 'reaction-0');
      expect(entries.single.attempts, 2);
    });

    test('readAll ignores pending records of another intent', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      await journal.appendWire(
        intentName: 'OtherIntent',
        wirePayload: const <String, Object?>{'x': 1},
      );

      await deadLetter.write(_entry());

      expect(await deadLetter.readAll(), hasLength(1));
    });

    test('remove commits the entry so it is never read again', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      final entryId = await deadLetter.write(_entry());

      await deadLetter.remove(entryId);

      expect(await deadLetter.readAll(), isEmpty);
      expect((await journal.readAll()).single.status, ZfaWalStatus.committed);
    });

    test('a corrupt failure wire decodes as an unexpected failure', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      await journal.appendWire(
        intentName: ZfaWalReactionDeadLetter.recordIntentName,
        wirePayload: <String, Object?>{
          'intentName': 'Intent',
          'intent': <String, Object?>{'id': 'a'},
          'failure': <String, Object?>{'kind': 'nope'},
          'attempts': 1,
        },
      );

      final entries = await deadLetter.readAll();

      expect(entries, hasLength(1));
      expect(entries.single.reactionId, isNull);
      expect(
        entries.single.failure,
        isA<UnexpectedFailure>().having(
          (f) => f.message,
          'message',
          'corrupt reaction dead letter',
        ),
      );
    });
    test(
      'a corrupt record decodes as an entry instead of aborting the read',
      () async {
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final deadLetter = ZfaWalReactionDeadLetter(
          journal,
          intentCodec: _IntentCodec(),
        );
        await journal.appendWire(
          intentName: ZfaWalReactionDeadLetter.recordIntentName,
          wirePayload: <String, Object?>{
            'intentName': 42,
            'intent': 'not-a-map',
            'failure': AppFailure.storage(message: 'disk').toWire(),
            'attempts': 'many',
          },
        );
        await deadLetter.write(_entry());

        final entries = await deadLetter.readAll();

        expect(entries, hasLength(2), reason: 'the good entry still reads');
        expect(entries.first.intentName, '');
        expect(entries.first.intent, isNull);
        expect(entries.first.reactionId, isNull);
        expect(entries.first.attempts, 1);
        expect(entries.first.failure, isA<UnexpectedFailure>());
        expect(entries.last.intent, const _Intent('a'));
      },
    );
  });

  group('ZfaSupervisor reaction recovery', () {
    test('recover replays a dead-lettered hop and removes it', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      final replayed = <Object?>[];
      final supervisor =
          ZfaSupervisor(
            storage: InMemoryJournalStorage(),
            reactionDeadLetter: deadLetter,
          )..registerReactionReplay(
            intentName: 'Intent',
            runner: (intent, _) async {
              replayed.add(intent);
              return Result<Object?, AppFailure>.ok(null);
            },
          );
      await deadLetter.write(_entry());

      final first = await supervisor.recover(ZfaContext.root());

      expect(first.valueOrNull, 1);
      expect(replayed, <Object?>[const _Intent('a')]);
      expect(await deadLetter.readAll(), isEmpty);
      final second = await supervisor.recover(ZfaContext.root());
      expect(second.valueOrNull, 0);
      expect(replayed, hasLength(1), reason: 'a replayed entry is removed');
    });

    test(
      'recover drains a WAL-backed dead letter sharing the journal',
      () async {
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final deadLetter = ZfaWalReactionDeadLetter(
          journal,
          intentCodec: _IntentCodec(),
        );
        final replayed = <Object?>[];
        final supervisor =
            ZfaSupervisor(journal: journal, reactionDeadLetter: deadLetter)
              ..registerReactionReplay(
                intentName: 'Intent',
                runner: (intent, _) async {
                  replayed.add(intent);
                  return Result<Object?, AppFailure>.ok(null);
                },
              );
        await deadLetter.write(_entry());

        final outcome = await supervisor.recover(ZfaContext.root());

        expect(outcome.valueOrNull, 1);
        expect(replayed, <Object?>[const _Intent('a')]);
        expect(await deadLetter.readAll(), isEmpty);
      },
    );

    test('recover without a dead letter answers the journal count', () async {
      final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage());

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.valueOrNull, 0);
    });

    test('a journal failure ends recover before the dead letter', () async {
      final storage = InMemoryJournalStorage();
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: 'UnsafeIntent',
          intentDigest: 'd',
          wirePayload: const <String, Object?>{},
          replaySafe: false,
          status: ZfaWalStatus.pending,
        ),
      );
      final deadLetter = InMemoryReactionDeadLetter();
      await deadLetter.write(_entry());
      final supervisor = ZfaSupervisor(
        storage: storage,
        reactionDeadLetter: deadLetter,
      );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.isErr, isTrue);
      expect(await deadLetter.readAll(), hasLength(1));
    });

    test('an unregistered replay is reported with its fix hint', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      await deadLetter.write(_entry());
      final supervisor = ZfaSupervisor(
        storage: InMemoryJournalStorage(),
        reactionDeadLetter: deadLetter,
      );

      final outcome = await supervisor.recover(ZfaContext.root());

      final failure = outcome.errorOrNull!;
      expect(failure.code, 'unregistered_reaction_replay');
      expect(failure.isRetryable, isFalse);
      expect(
        failure.message,
        contains('registerReactionReplay(intentName: "Intent"'),
      );
      expect(await deadLetter.readAll(), hasLength(1));
    });

    test('a failing replay keeps its entry', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      await deadLetter.write(_entry());
      final failure = AppFailure.storage(message: 'replay broke');
      final supervisor =
          ZfaSupervisor(
            storage: InMemoryJournalStorage(),
            reactionDeadLetter: deadLetter,
          )..registerReactionReplay(
            intentName: 'Intent',
            runner: (_, _) async => Result<Object?, AppFailure>.err(failure),
          );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.errorOrNull, same(failure));
      expect(await deadLetter.readAll(), hasLength(1));
    });

    test('the dead-letter sweep is bounded by recoveryBound', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      await deadLetter.write(_entry());
      await deadLetter.write(_entry(intent: const _Intent('b')));
      final supervisor =
          ZfaSupervisor(
            storage: InMemoryJournalStorage(),
            reactionDeadLetter: deadLetter,
            recoveryBound: 1,
          )..registerReactionReplay(
            intentName: 'Intent',
            runner: (_, _) async => Result<Object?, AppFailure>.ok(null),
          );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.valueOrNull, 1);
      expect(await deadLetter.readAll(), hasLength(1));
    });

    test(
      'recover rehydrates pending intents through the supervisor registry when '
      'the journal itself has none',
      () async {
        // The journal a caller gets from a storage alone has no registry of
        // its own (ZfaWalJournal(storage)); recovery must still rehydrate
        // through the supervisor's registry instead of failing closed.
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final supervisor = ZfaSupervisor(journal: journal)
          ..registerUseCase<_ReplayIntent, String>(
            intentName: 'ReplayIntent',
            decodeIntent: (wire) => _ReplayIntent(wire['id']! as String),
            useCase: _OkUseCase(),
          );
        await journal.appendWire(
          intentName: 'ReplayIntent',
          wirePayload: <String, Object?>{'id': 'pending'},
          replaySafe: true,
        );

        final outcome = await supervisor.recover(ZfaContext.root());

        expect(
          outcome.valueOrNull,
          1,
          reason: 'the pending intent replays through the supervisor registry',
        );
        expect((await journal.readAll()).single.status, ZfaWalStatus.committed);
      },
    );

    test('recover refuses a corrupt dead-letter entry with a null intent '
        'without invoking the runner', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      // A journaled dead-letter record whose payload the codec refuses: the
      // entry decodes to a null intent, exactly the shape a runner must
      // never be handed.
      await journal.appendWire(
        intentName: ZfaWalReactionDeadLetter.recordIntentName,
        wirePayload: <String, Object?>{
          'intentName': 'Intent',
          'intent': 'not-a-map',
          'failure': AppFailure.storage(message: 'disk').toWire(),
          'attempts': 1,
        },
      );
      final invoked = <Object?>[];
      final supervisor =
          ZfaSupervisor(journal: journal, reactionDeadLetter: deadLetter)
            ..registerReactionReplay(
              intentName: 'Intent',
              runner: (intent, _) async {
                invoked.add(intent);
                return Result<Object?, AppFailure>.ok(null);
              },
            );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<StorageFailure>());
      expect(outcome.errorOrNull!.code, 'corrupt_reaction_dead_letter');
      expect(
        invoked,
        isEmpty,
        reason: 'the runner is never invoked with a null intent',
      );
      expect(await deadLetter.readAll(), hasLength(1));
    });

    test('recover refuses a dead-letter entry whose payload no longer matches '
        'its digest without invoking the runner', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final deadLetter = ZfaWalReactionDeadLetter(
        journal,
        intentCodec: _IntentCodec(),
      );
      // A record carrying a dead-letter payload but a stale intentDigest:
      // without the digest check it would decode and replay as if intact.
      await journal.storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: ZfaWalReactionDeadLetter.recordIntentName,
          intentDigest: 'tampered-digest',
          wirePayload: <String, Object?>{
            'intentName': 'Intent',
            'intent': <String, Object?>{'id': 'x'},
            'failure': AppFailure.storage(message: 'disk').toWire(),
            'attempts': 1,
          },
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final invoked = <Object?>[];
      final supervisor =
          ZfaSupervisor(journal: journal, reactionDeadLetter: deadLetter)
            ..registerReactionReplay(
              intentName: 'Intent',
              runner: (intent, _) async {
                invoked.add(intent);
                return Result<Object?, AppFailure>.ok(null);
              },
            );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<StorageFailure>());
      expect(outcome.errorOrNull!.code, 'corrupt_reaction_dead_letter');
      expect(invoked, isEmpty, reason: 'the tampered entry is not replayed');
    });

    test('recover reports a throwing replay runner as a typed StorageFailure '
        'instead of letting it escape', () async {
      final deadLetter = InMemoryReactionDeadLetter();
      await deadLetter.write(_entry());
      final supervisor =
          ZfaSupervisor(
            storage: InMemoryJournalStorage(),
            reactionDeadLetter: deadLetter,
          )..registerReactionReplay(
            intentName: 'Intent',
            runner: (_, _) async => throw StateError('replay blew up'),
          );

      final outcome = await supervisor.recover(ZfaContext.root());

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull, isA<StorageFailure>());
      expect(outcome.errorOrNull!.code, 'reaction_replay_crashed');
      expect(
        await deadLetter.readAll(),
        hasLength(1),
        reason: 'a crashed replay keeps its entry',
      );
    });
  });
}
