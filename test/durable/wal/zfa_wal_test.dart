import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only value intent standing in for a generated `@ZorphyIntent` leaf
/// so the WAL journal and supervisor (ZFC-014, #79) can be unit-tested without
/// a codegen step.
final class _Intent implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _Intent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Intent($id)';
}

const _intentName = 'TestIntent';

Map<String, Object?> _encode(ZorphyIntentBase intent) => <String, Object?>{
  'id': (intent as _Intent).id,
};

_Intent _decode(Map<String, Object?> wire) => _Intent(wire['id'] as String);

final class _OkUseCase extends ZfaUseCase<_Intent, String> {
  _OkUseCase({this.fail = false, this.calls});

  final bool fail;
  final List<String>? calls;

  @override
  Future<String> execute(_Intent intent, ZfaContext ctx) async {
    calls?.add(intent.id);
    if (fail) throw AppFailure.storage(message: 'disk');
    return 'ok:${intent.id}';
  }
}

void main() {
  group('ZfaWalJournal', () {
    test(
      'appendWire assigns monotonic sequences from the storage max',
      () async {
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final first = await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('a')),
        );
        final second = await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('b')),
        );
        expect(first.sequence, 1);
        expect(second.sequence, 2);
        expect(first.status, ZfaWalStatus.pending);
        expect(await journal.readUncommitted(), hasLength(2));
      },
    );

    test('markCommitted flips exactly the named record', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final first = await journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('a')),
      );
      await journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('b')),
      );
      await journal.markCommitted(first.recordId);
      final pending = await journal.readUncommitted();
      expect(pending, hasLength(1));
      expect(pending.single.sequence, 2);
      expect((await journal.readAll()).first.status, ZfaWalStatus.committed);
    });

    test(
      'resume numbering continues from the storage max after reopen',
      () async {
        final storage = InMemoryJournalStorage();
        await storage.append(
          ZfaWalRecord.fromTrusted(
            sequence: 7,
            intentName: _intentName,
            intentDigest: 'digest-7',
            wirePayload: _encode(const _Intent('seed')),
            replaySafe: true,
            status: ZfaWalStatus.pending,
          ),
        );
        final journal = ZfaWalJournal(storage);
        final next = await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('late')),
        );
        expect(next.sequence, 8);
      },
    );

    test(
      'appendIntent journals the encoded intent under its type name',
      () async {
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final record = await journal.appendIntent(
          const _Intent('a'),
          encodeWire: _encode,
        );
        expect(record.intentName, '_Intent');
        expect(record.wirePayload, <String, Object?>{'id': 'a'});
      },
    );

    test('computeIntentDigest is order-independent and payload-sensitive', () {
      final a = ZfaWalJournal.computeIntentDigest(<String, Object?>{
        'x': 1,
        'y': <String, Object?>{'b': 2, 'a': 3},
      });
      final b = ZfaWalJournal.computeIntentDigest(<String, Object?>{
        'y': <String, Object?>{'a': 3, 'b': 2},
        'x': 1,
      });
      final c = ZfaWalJournal.computeIntentDigest(<String, Object?>{
        'x': 2,
        'y': <String, Object?>{'b': 2, 'a': 3},
      });
      expect(a, b);
      expect(a, isNot(c));
      // Stable across repeated calls (no per-isolate randomization): the digest
      // is persisted into recordId and must be reproducible after a restart.
      expect(
        ZfaWalJournal.computeIntentDigest(<String, Object?>{
          'x': 1,
          'y': <String, Object?>{'b': 2, 'a': 3},
        }),
        a,
      );
    });

    test('a nil registry rehydrate fails with unregistered_wal_intent', () {
      final registry = ZfaIntentRegistry();
      final outcome = registry.rehydrate(
        _intentName,
        const <String, Object?>{},
      );
      expect(outcome.isErr, isTrue);
      expect(outcome.fold((_) => '', (f) => f.code), 'unregistered_wal_intent');
    });

    test('registry rehydrate decodes through the registered decoder', () {
      final registry = ZfaIntentRegistry()
        ..register<_Intent>(intentName: _intentName, decode: _decode);
      final outcome = registry.rehydrate(_intentName, <String, Object?>{
        'id': 'z',
      });
      expect(outcome.fold((v) => v, (f) => fail('$f')), const _Intent('z'));
    });

    test('registry rehydrate wraps a throwing decoder as corrupt payload', () {
      final registry = ZfaIntentRegistry()
        ..register<_Intent>(
          intentName: _intentName,
          decode: (_) => throw const FormatException('bad'),
        );
      final outcome = registry.rehydrate(
        _intentName,
        const <String, Object?>{},
      );
      expect(outcome.isErr, isTrue);
      expect(
        outcome.fold((_) => '', (f) => f.code),
        'corrupt_wal_intent_payload',
      );
    });

    test('registry isRegistered reflects the registered decoders', () {
      final registry = ZfaIntentRegistry();
      expect(registry.isRegistered(_intentName), isFalse);
      registry.register<_Intent>(intentName: _intentName, decode: _decode);
      expect(registry.isRegistered(_intentName), isTrue);
      expect(registry.isRegistered('Other'), isFalse);
    });

    test('a duplicate registration throws ArgumentError.value', () {
      final registry = ZfaIntentRegistry()
        ..register<_Intent>(intentName: _intentName, decode: _decode);
      expect(
        () => registry.register<_Intent>(
          intentName: _intentName,
          decode: _decode,
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.invalidValue, 'invalidValue', _intentName)
              .having((e) => e.name, 'name', 'intentName')
              .having(
                (e) => e.message,
                'message',
                'already registered in ZfaIntentRegistry',
              ),
        ),
      );
    });

    test('registry rehydrate surfaces an AppFailure thrown by the decoder', () {
      final registry = ZfaIntentRegistry()
        ..register<_Intent>(
          intentName: _intentName,
          decode: (_) => throw AppFailure.policyDenied(message: 'denied'),
        );
      final outcome = registry.rehydrate(
        _intentName,
        const <String, Object?>{},
      );
      expect(outcome.isErr, isTrue);
      expect(outcome.fold((_) => '', (f) => f), isA<PolicyDeniedFailure>());
    });

    test(
      'storage append replaces an existing record in place by recordId',
      () async {
        final storage = InMemoryJournalStorage();
        final original = ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: 'd1',
          wirePayload: _encode(const _Intent('a')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        );
        await storage.append(original);
        await storage.append(original.copyWith(status: ZfaWalStatus.committed));
        final all = await storage.readAll();
        expect(all, hasLength(1));
        expect(all.single.status, ZfaWalStatus.committed);
        expect(all.single.recordId, original.recordId);
      },
    );

    test(
      'a no-arg journal defaults to an in-memory storage and compacts through',
      () async {
        final journal = ZfaWalJournal();
        expect(journal.storage, isA<InMemoryJournalStorage>());
        await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('a')),
        );
        await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('b')),
        );
        await journal.compactThrough(1);
        expect((await journal.readAll()).map((r) => r.sequence), <int>[2]);
      },
    );

    test('resolveIntent without a registry fails with missing registry', () {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final outcome = journal.resolveIntent(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: 'd',
          wirePayload: _encode(const _Intent('a')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      expect(outcome.isErr, isTrue);
      expect(
        outcome.fold((_) => '', (f) => f.code),
        'missing_wal_intent_registry',
      );
    });

    test('resolveIntent fails closed on a digest mismatch before decoding', () {
      // The decoder would happily accept the tampered payload, so the digest is
      // the only thing standing between a corrupted append and a replay (#114).
      final decoded = <String>[];
      final journal = ZfaWalJournal(
        InMemoryJournalStorage(),
        ZfaIntentRegistry()..register<_Intent>(
          intentName: _intentName,
          decode: (wire) {
            decoded.add('${wire['id']}');
            return _Intent(wire['id'] as String);
          },
        ),
      );
      final payload = _encode(const _Intent('tampered'));
      final outcome = journal.resolveIntent(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: 'deadbeefdeadbeef',
          wirePayload: payload,
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final failure = outcome.fold((_) => fail('expected Err'), (f) => f);
      expect(failure, isA<StorageFailure>());
      expect(failure.code, 'corrupt_wal_intent_payload');
      expect(failure.isRetryable, isFalse);
      expect(failure.message, contains('wal-1-deadbeefdeadbeef'));
      expect(failure.message, contains('deadbeefdeadbeef'));
      expect(
        failure.message,
        contains(ZfaWalJournal.computeIntentDigest(payload)),
      );
      // The decoder never ran: corruption is caught before the rehydration.
      expect(decoded, isEmpty);
    });

    test('resolveIntent replays a record whose digest matches', () {
      final journal = ZfaWalJournal(
        InMemoryJournalStorage(),
        ZfaIntentRegistry()
          ..register<_Intent>(intentName: _intentName, decode: _decode),
      );
      final payload = _encode(const _Intent('ok'));
      final outcome = journal.resolveIntent(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(payload),
          wirePayload: payload,
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      expect(outcome.fold((v) => v, (f) => fail('$f')), const _Intent('ok'));
    });
  });

  group('ZfaSupervisor', () {
    test(
      'dispatch journals pending, runs the use case, and commits on Ok',
      () async {
        final storage = InMemoryJournalStorage();
        final supervisor = ZfaSupervisor(storage: storage)
          ..registerUseCase<_Intent, String>(
            intentName: _intentName,
            decodeIntent: _decode,
            useCase: _OkUseCase(),
          );
        final outcome = await supervisor.dispatch(
          _intentName,
          _encode(const _Intent('a')),
          ZfaContext.root(),
        );
        expect(outcome.fold((v) => v, (f) => fail('$f')), 'ok:a');
        final all = await storage.readAll();
        expect(all.single.status, ZfaWalStatus.committed);
        expect(all.single.intentName, _intentName);
      },
    );

    test(
      'dispatch leaves the record pending when the use case fails',
      () async {
        final storage = InMemoryJournalStorage();
        final supervisor = ZfaSupervisor(storage: storage)
          ..registerUseCase<_Intent, String>(
            intentName: _intentName,
            decodeIntent: _decode,
            useCase: _OkUseCase(fail: true),
          );
        final outcome = await supervisor.dispatch(
          _intentName,
          _encode(const _Intent('a')),
          ZfaContext.root(),
        );
        expect(outcome.isErr, isTrue);
        expect(await storage.readUncommitted(), hasLength(1));
      },
    );

    test(
      'dispatch of an unregistered intent fails with unregistered_wal_intent',
      () async {
        final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage());
        final outcome = await supervisor.dispatch(
          'Nope',
          const <String, Object?>{},
          ZfaContext.root(),
        );
        expect(outcome.isErr, isTrue);
        expect(
          outcome.fold((_) => '', (f) => f.code),
          'unregistered_wal_intent',
        );
        expect(await supervisor.journal.readUncommitted(), isEmpty);
      },
    );

    test('recover replays pending intents and commits the successes', () async {
      final storage = InMemoryJournalStorage();
      final calls = <String>[];
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(calls: calls),
        );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('c')),
          ),
          wirePayload: _encode(const _Intent('c')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 2,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('d')),
          ),
          wirePayload: _encode(const _Intent('d')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final recovered = await supervisor.recover(ZfaContext.root());
      expect(recovered.fold((v) => v, (f) => fail('$f')), 2);
      expect(calls, <String>['c', 'd']);
      expect(await storage.readUncommitted(), isEmpty);
    });

    test('recover stops at the first replaySafe=false record with InterruptedFailure', () async {
      final storage = InMemoryJournalStorage();
      final calls = <String>[];
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(calls: calls),
        );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('unsafe')),
          ),
          wirePayload: _encode(const _Intent('unsafe')),
          replaySafe: false,
          status: ZfaWalStatus.pending,
        ),
      );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 2,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('after')),
          ),
          wirePayload: _encode(const _Intent('after')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final recovered = await supervisor.recover(ZfaContext.root());
      final failure = recovered.fold((_) => fail('expected Err'), (f) => f);
      expect(failure, isA<InterruptedFailure>());
      expect(failure.code, 'wal_unsafe_intent_interrupted');
      expect(calls, isEmpty);
      expect(await storage.readUncommitted(), hasLength(2));
    });

    test('recover is bounded by recoveryBound', () async {
      final storage = InMemoryJournalStorage();
      final calls = <String>[];
      final supervisor = ZfaSupervisor(storage: storage, recoveryBound: 1)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(calls: calls),
        );
      var sequence = 0;
      for (final id in <String>['a', 'b']) {
        sequence++;
        await storage.append(
          ZfaWalRecord.fromTrusted(
            sequence: sequence,
            intentName: _intentName,
            intentDigest: ZfaWalJournal.computeIntentDigest(
              _encode(_Intent(id)),
            ),
            wirePayload: _encode(_Intent(id)),
            replaySafe: true,
            status: ZfaWalStatus.pending,
          ),
        );
      }
      final recovered = await supervisor.recover(ZfaContext.root());
      expect(recovered.fold((v) => v, (f) => fail('$f')), 1);
      expect(calls, <String>['a']);
      expect(await storage.readUncommitted(), hasLength(1));
    });

    test('recover leaves a record pending when its replay fails', () async {
      final storage = InMemoryJournalStorage();
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(fail: true),
        );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('a')),
          ),
          wirePayload: _encode(const _Intent('a')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final recovered = await supervisor.recover(ZfaContext.root());
      expect(recovered.isErr, isTrue);
      expect(await storage.readUncommitted(), hasLength(1));
    });

    test('registerUseCase rejects a duplicate intentName', () {
      final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage())
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(),
        );
      expect(
        () => supervisor.registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('recoveryBound defaults to 64', () {
      expect(
        ZfaSupervisor(storage: InMemoryJournalStorage()).recoveryBound,
        64,
      );
    });

    test(
      'dispatch fails closed when the intent cannot be rehydrated',
      () async {
        final storage = InMemoryJournalStorage();
        final supervisor = ZfaSupervisor(storage: storage)
          ..registerUseCase<_Intent, String>(
            intentName: _intentName,
            decodeIntent: (_) => throw const FormatException('bad payload'),
            useCase: _OkUseCase(),
          );
        final outcome = await supervisor.dispatch(
          _intentName,
          const <String, Object?>{'id': 'x'},
          ZfaContext.root(),
        );
        expect(outcome.isErr, isTrue);
        expect(
          outcome.fold((_) => '', (f) => f.code),
          'corrupt_wal_intent_payload',
        );
      },
    );

    test('recover reports an unregistered intent with its fix hint', () async {
      final storage = InMemoryJournalStorage();
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: 'GhostIntent',
          intentDigest: 'd',
          wirePayload: const <String, Object?>{'id': 'g'},
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final supervisor = ZfaSupervisor(storage: storage);
      final outcome = await supervisor.recover(ZfaContext.root());
      expect(outcome.isErr, isTrue);
      final failure = outcome.fold((_) => null, (f) => f)!;
      expect(failure.code, 'unregistered_wal_intent');
      expect(failure.isRetryable, isFalse);
      expect(
        failure.message,
        contains('call supervisor.registerUseCase(intentName: "GhostIntent"'),
      );
      // The record stays pending: recovery never drops an intent it cannot replay.
      expect(await storage.readUncommitted(), hasLength(1));
    });

    test('recover fails closed when a registered decoder throws', () async {
      final storage = InMemoryJournalStorage();
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: (_) => throw const FormatException('bad payload'),
          useCase: _OkUseCase(),
        );
      await storage.append(
        ZfaWalRecord.fromTrusted(
          sequence: 1,
          intentName: _intentName,
          intentDigest: ZfaWalJournal.computeIntentDigest(
            _encode(const _Intent('c')),
          ),
          wirePayload: _encode(const _Intent('c')),
          replaySafe: true,
          status: ZfaWalStatus.pending,
        ),
      );
      final outcome = await supervisor.recover(ZfaContext.root());
      expect(outcome.isErr, isTrue);
      expect(
        outcome.fold((_) => '', (f) => f.code),
        'corrupt_wal_intent_payload',
      );
      expect(await storage.readUncommitted(), hasLength(1));
    });
  });
}
