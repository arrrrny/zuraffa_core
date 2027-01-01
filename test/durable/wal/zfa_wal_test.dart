import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A test-only value intent standing in for a generated `@ZorphyIntent` leaf
/// so the WAL journal and supervisor (ZFC-014, #79) can be unit-tested without
/// a codegen step.
///
/// It declares its replay contract the way a generated leaf does: zorphy emits
/// `bool get replaySafe` from the archetype's `@ZorphyIntent(replaySafe: …)`
/// decision, so implementing [ZfaReplayDeclaringIntent] is exactly the shape a
/// generated intent has — and the supervisor reads it instead of a flag
/// (zuraffa_core#154).
final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZfaReplayDeclaringIntent {
  const _Intent(this.id);

  final String id;

  @override
  bool get replaySafe => true;

  @override
  bool operator ==(Object other) => other is _Intent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Intent($id)';
}

/// The `replaySafe: false` sibling: an intent whose side effects must never be
/// replayed after a crash, and whose archetype decision no call-site flag can
/// widen (#154).
final class _UnsafeIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZfaReplayDeclaringIntent {
  const _UnsafeIntent(this.id);

  final String id;

  @override
  bool get replaySafe => false;

  @override
  bool operator ==(Object other) => other is _UnsafeIntent && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_UnsafeIntent($id)';
}

/// An intent that declares no replay contract at all — neither a generated leaf
/// nor this fixture's sibling. The journal must fail closed on it.
final class _PlainIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _PlainIntent(this.id);

  final String id;
}

/// What a PRE-#864 generated `@ZorphyIntent` leaf looks like from the kernel's
/// side: the `replaySafe` getter is there (zorphy emits it from the archetype's
/// `@ZorphyIntent(replaySafe:)`), but the class implements no kernel interface
/// because the old emitter dropped a declaration's `implements` clause. The
/// kernel reads the contract nominally now, so this legacy shape fails closed.
final class _StructuralIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _StructuralIntent(this.id);

  final String id;

  bool get replaySafe => true;
}

/// The structural sibling that declares `replaySafe: false`: the decision is
/// read, and it is the crash-fence one.
final class _StructuralUnsafeIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _StructuralUnsafeIntent(this.id);

  final String id;

  bool get replaySafe => false;
}

/// The same structural shape declaring a non-`bool` member, which is not a
/// replay decision and must therefore fail closed.
final class _StringlyIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _StringlyIntent(this.id);

  final String id;

  String get replaySafe => 'yes';
}

const _intentName = 'TestIntent';
const _unsafeIntentName = 'UnsafeTestIntent';

Map<String, Object?> _encode(ZorphyIntentBase intent) => <String, Object?>{
  'id': (intent as _Intent).id,
};

Map<String, Object?> _encodeUnsafe(ZorphyIntentBase intent) =>
    <String, Object?>{'id': (intent as _UnsafeIntent).id};

Map<String, Object?> _encodePlain(ZorphyIntentBase intent) => <String, Object?>{
  'id': (intent as _PlainIntent).id,
};

Map<String, Object?> _encodeStructural(ZorphyIntentBase intent) =>
    <String, Object?>{'id': (intent as _StructuralIntent).id};

Map<String, Object?> _encodeStringly(ZorphyIntentBase intent) =>
    <String, Object?>{'id': (intent as _StringlyIntent).id};

Map<String, Object?> _encodeStructuralUnsafe(ZorphyIntentBase intent) =>
    <String, Object?>{'id': (intent as _StructuralUnsafeIntent).id};

_Intent _decode(Map<String, Object?> wire) => _Intent(wire['id'] as String);

_UnsafeIntent _decodeUnsafe(Map<String, Object?> wire) =>
    _UnsafeIntent(wire['id'] as String);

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

final class _UnsafeUseCase extends ZfaUseCase<_UnsafeIntent, String> {
  _UnsafeUseCase({this.fail = false});

  final bool fail;

  @override
  Future<String> execute(_UnsafeIntent intent, ZfaContext ctx) async {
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

    test('a no-arg journal defaults to an in-memory storage and compacts through', () async {
      final journal = ZfaWalJournal();
      expect(journal.storage, isA<InMemoryJournalStorage>());
      final r1 = await journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('a')),
      );
      await journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('b')),
      );
      // #811: compactThrough drops the COMMITTED seq-1 and retains the PENDING
      // seq-2 — the old drop-all wrongly removed the pending record too.
      await journal.markCommitted(r1.recordId);
      await journal.compactThrough(1);
      expect((await journal.readAll()).map((r) => r.sequence), <int>[2]);
    });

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

  group('replay safety is derived from the intent archetype (#154)', () {
    test('dispatch stamps a replay-safe intent replaySafe=true', () async {
      final storage = InMemoryJournalStorage();
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _OkUseCase(),
        );
      await supervisor.dispatch(
        _intentName,
        _encode(const _Intent('a')),
        ZfaContext.root(),
      );
      expect((await storage.readAll()).single.replaySafe, isTrue);
    });

    test('dispatch stamps a replay-unsafe intent replaySafe=false', () async {
      final storage = InMemoryJournalStorage();
      final supervisor = ZfaSupervisor(storage: storage)
        ..registerUseCase<_UnsafeIntent, String>(
          intentName: _unsafeIntentName,
          decodeIntent: _decodeUnsafe,
          useCase: _UnsafeUseCase(),
        );
      await supervisor.dispatch(
        _unsafeIntentName,
        _encodeUnsafe(const _UnsafeIntent('a')),
        ZfaContext.root(),
      );
      expect((await storage.readAll()).single.replaySafe, isFalse);
    });

    test(
      'an unsafe archetype fences its own dispatched record and no flag exists',
      () async {
        final storage = InMemoryJournalStorage();
        final supervisor = ZfaSupervisor(storage: storage)
          ..registerUseCase<_UnsafeIntent, String>(
            intentName: _unsafeIntentName,
            decodeIntent: _decodeUnsafe,
            useCase: _UnsafeUseCase(fail: true),
          );
        // The use case fails, so the record stays pending for the next boot.
        await supervisor.dispatch(
          _unsafeIntentName,
          _encodeUnsafe(const _UnsafeIntent('charge')),
          ZfaContext.root(),
        );
        final next = ZfaSupervisor(storage: storage)
          ..registerUseCase<_UnsafeIntent, String>(
            intentName: _unsafeIntentName,
            decodeIntent: _decodeUnsafe,
            useCase: _UnsafeUseCase(),
          );
        final recovered = await next.recover(ZfaContext.root());
        final failure = recovered.fold((_) => fail('expected Err'), (f) => f);
        expect(failure, isA<InterruptedFailure>());
        expect(failure.code, 'wal_unsafe_intent_interrupted');
        expect(await storage.readUncommitted(), hasLength(1));
      },
    );

    test('appendIntent derives replaySafe from the intent', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final safe = await journal.appendIntent(
        const _Intent('s'),
        encodeWire: _encode,
      );
      expect(safe.replaySafe, isTrue);
      final unsafe = await journal.appendIntent(
        const _UnsafeIntent('u'),
        encodeWire: _encodeUnsafe,
      );
      expect(unsafe.replaySafe, isFalse);
    });

    test('appendIntent fails closed on an intent with no contract', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final record = await journal.appendIntent(
        const _PlainIntent('p'),
        encodeWire: _encodePlain,
      );
      expect(record.replaySafe, isFalse);
    });

    test(
      'appendIntent fails closed on a legacy leaf carrying only the getter',
      () async {
        // Pre-#864 parts have the getter but cannot implement the kernel
        // interface; the nominal read treats them as undeclared.
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final record = await journal.appendIntent(
          const _StructuralIntent('g'),
          encodeWire: _encodeStructural,
        );
        expect(record.replaySafe, isFalse);
      },
    );

    test(
      'appendIntent reads a structural replaySafe=false as unsafe',
      () async {
        final journal = ZfaWalJournal(InMemoryJournalStorage());
        final record = await journal.appendIntent(
          const _StructuralUnsafeIntent('gu'),
          encodeWire: _encodeStructuralUnsafe,
        );
        expect(record.replaySafe, isFalse);
      },
    );

    test('appendIntent rejects a non-bool replay decision as unsafe', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final record = await journal.appendIntent(
        const _StringlyIntent('s'),
        encodeWire: _encodeStringly,
      );
      expect(record.replaySafe, isFalse);
    });
  });

  group('ZfaSupervisor.drainAndClose', () {
    test('refuses a dispatch once closed', () async {
      final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage());
      expect(
        await supervisor.drainAndClose(Duration.zero),
        ZfaDrainOutcome.drained,
      );
      final refused = await supervisor.dispatch(
        'anything',
        const <String, Object?>{},
        ZfaContext.root(),
      );
      expect(refused.isErr, isTrue);
      expect(refused.errorOrNull!.code, 'supervisor.closed');
    });

    test('waits for the dispatch in flight', () async {
      final gate = Completer<void>();
      final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage())
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _GatedUseCase(gate.future),
        );
      final dispatch = supervisor.dispatch(
        _intentName,
        _encode(const _Intent('a')),
        ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);

      var drained = false;
      final drain = supervisor.drainAndClose(const Duration(seconds: 5)).then((
        outcome,
      ) {
        drained = true;
        return outcome;
      });
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(drained, isFalse, reason: 'the dispatch is still running');

      gate.complete();
      expect((await dispatch).valueOrNull, 'ok:a');
      expect(await drain, ZfaDrainOutcome.drained);
      // The committed record is on the storage: the drain flushed the journal.
      expect(
        (await supervisor.journal.readAll()).single.status,
        ZfaWalStatus.committed,
      );
    });

    test('a dispatch outliving the budget times out', () async {
      final gate = Completer<void>();
      final supervisor = ZfaSupervisor(storage: InMemoryJournalStorage())
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _GatedUseCase(gate.future),
        );
      final dispatch = supervisor.dispatch(
        _intentName,
        _encode(const _Intent('a')),
        ZfaContext.root(),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        await supervisor.drainAndClose(const Duration(milliseconds: 10)),
        ZfaDrainOutcome.timedOut,
      );
      gate.complete();
      await dispatch;
    });

    test('bounds the journal flush by the same budget', () async {
      final gate = Completer<void>();
      final supervisor = ZfaSupervisor(
        storage: _HangingAppendStorage(gate.future),
      );
      final append = supervisor.journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('a')),
      );
      await Future<void>.delayed(Duration.zero);

      final stopwatch = Stopwatch()..start();
      expect(
        await supervisor.drainAndClose(const Duration(milliseconds: 20)),
        ZfaDrainOutcome.timedOut,
      );
      stopwatch.stop();
      expect(
        stopwatch.elapsed,
        lessThan(const Duration(seconds: 5)),
        reason: 'the flush is bounded by the remaining budget',
      );

      gate.complete();
      await append;
    });

    test('the flush shares one budget with the dispatch wait', () async {
      final segment = _GatedSegment();
      final useCaseGate = Completer<void>();
      final useCaseStarted = Completer<void>();
      final supervisor = ZfaSupervisor(storage: JsonlJournalStorage(segment))
        ..registerUseCase<_Intent, String>(
          intentName: _intentName,
          decodeIntent: _decode,
          useCase: _SignallingGatedUseCase(
            started: useCaseStarted,
            gate: useCaseGate.future,
          ),
        );

      final dispatch = supervisor.dispatch(
        _intentName,
        _encode(const _Intent('a')),
        ZfaContext.root(),
      );
      await useCaseStarted.future;

      // A mutation queued behind the dispatch's own append: the flush waits on
      // it, so the budget the flush is handed decides the outcome.
      segment.holdNextAppend();
      final queued = supervisor.journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('b')),
      );

      const budget = Duration(seconds: 1);
      final stopwatch = Stopwatch()..start();
      final drain = supervisor.drainAndClose(budget);

      // Spend part of the budget on the dispatch, then settle it.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      useCaseGate.complete();
      final spent = stopwatch.elapsed;
      expect(
        spent,
        lessThan(budget),
        reason:
            'the dispatch settled inside the budget, so the flush has a '
            'remainder to compare against',
      );

      // Release the queued append one `spent` after the shared deadline
      // (`budget` from now): a flush bounded by the REMAINDER of the budget has
      // already timed out, while one bounded by `budget + spent` is still
      // waiting and drains. Either way the margins are `spent`.
      final release = Timer(budget, segment.releaseAppend);
      expect(await drain, ZfaDrainOutcome.timedOut);
      release.cancel();
      segment.releaseAppend();
      await queued;
      await dispatch;
    });
  });
  group('mutation ordering (#433)', () {
    test(
      'a compactThrough overlapping an appendWire never drops the record',
      () async {
        final segment = _GatedSegment();
        final journal = ZfaWalJournal(JsonlJournalStorage(segment));
        final first = await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('a')),
        );

        // Suspend the compaction between its segment read and its rewrite.
        segment.holdNextWrite();
        final compact = journal.compactThrough(1);
        await segment.writeReached.future;

        final append = journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('b')),
        );
        await _drainEventQueue();
        expect(
          segment.appends,
          1,
          reason: 'the append is queued behind the suspended compaction',
        );
        segment.releaseWrite();

        final appended = await append;
        await compact;
        final all = await journal.readAll();
        // r1 is pending and retained by compactThrough(1) (#626): a compaction
        // drops committed records at/below the sequence and keeps pending ones.
        // The point of this test is that the concurrent append (r2, `appended`)
        // is not lost by the interleaving.
        expect(all.map((record) => record.recordId), <String>[
          first.recordId,
          appended.recordId,
        ]);
      },
    );

    test('a markCommitted waits for an in-flight append', () async {
      final segment = _GatedSegment();
      final journal = ZfaWalJournal(JsonlJournalStorage(segment));
      final first = await journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('a')),
      );

      segment.holdNextAppend();
      final append = journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('b')),
      );
      await segment.appendReached.future;
      final commit = journal.markCommitted(first.recordId);
      await _drainEventQueue();
      expect(
        segment.appends,
        2,
        reason: 'the commit is queued behind the suspended append',
      );
      segment.releaseAppend();

      await append;
      await commit;
      expect((await journal.readAll()).first.status, ZfaWalStatus.committed);
    });

    test(
      'a failed mutation does not poison the ones queued after it',
      () async {
        final segment = _GatedSegment()..failNextAppend();
        final journal = ZfaWalJournal(JsonlJournalStorage(segment));
        await expectLater(
          journal.appendWire(
            intentName: _intentName,
            wirePayload: _encode(const _Intent('a')),
          ),
          throwsA(isA<StateError>()),
        );
        final record = await journal.appendWire(
          intentName: _intentName,
          wirePayload: _encode(const _Intent('b')),
        );
        // The failed append journaled nothing, so the next one still gets the
        // first free sequence and the log holds exactly it.
        expect(record.sequence, 1);
        expect((await journal.readAll()).single.recordId, record.recordId);
      },
    );

    test('a close is ordered before an operation requested after it', () async {
      final segment = _GatedSegment();
      final journal = ZfaWalJournal(JsonlJournalStorage(segment));

      segment.holdNextClose();
      final close = journal.close();
      await segment.closeReached.future;
      final append = journal.appendWire(
        intentName: _intentName,
        wirePayload: _encode(const _Intent('a')),
      );
      await _drainEventQueue();
      expect(
        segment.appends,
        0,
        reason: 'the append is queued behind the suspended close',
      );
      segment.releaseClose();

      await close;
      await append;
      expect(segment.appends, 1);
    });
  });
}

/// Lets every pending microtask and zero-delay timer run, so a test can
/// observe what a suspended operation did NOT let through.
Future<void> _drainEventQueue() async {
  for (var turn = 0; turn < 20; turn += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// An [InMemoryJournalSegment] whose next append, rewrite or close can be
/// held, so a test can suspend one journal mutation mid-flight and observe
/// what a concurrent mutation does while it waits.
final class _GatedSegment implements ZfaJournalSegment {
  _GatedSegment([List<int> bytes = const <int>[]])
    : _inner = InMemoryJournalSegment(bytes);

  final InMemoryJournalSegment _inner;
  Completer<void>? _appendGate;
  Completer<void>? _writeGate;
  Completer<void>? _closeGate;
  final Completer<void> appendReached = Completer<void>();
  final Completer<void> writeReached = Completer<void>();
  final Completer<void> closeReached = Completer<void>();
  int appends = 0;
  int reads = 0;
  int closes = 0;
  bool _failAppend = false;

  /// Makes the next [appendBytes] throw instead of persisting.
  void failNextAppend() => _failAppend = true;

  void holdNextAppend() => _appendGate = Completer<void>();
  void releaseAppend() {
    _appendGate?.complete();
    _appendGate = null;
  }

  void holdNextWrite() => _writeGate = Completer<void>();
  void releaseWrite() {
    _writeGate?.complete();
    _writeGate = null;
  }

  void holdNextClose() => _closeGate = Completer<void>();
  void releaseClose() {
    _closeGate?.complete();
    _closeGate = null;
  }

  @override
  Future<List<int>> readBytes() {
    reads += 1;
    return _inner.readBytes();
  }

  @override
  Future<void> writeBytes(List<int> bytes) async {
    final gate = _writeGate;
    if (gate != null) {
      if (!writeReached.isCompleted) writeReached.complete();
      await gate.future;
    }
    await _inner.writeBytes(bytes);
  }

  @override
  Future<void> appendBytes(List<int> bytes) async {
    appends += 1;
    if (_failAppend) {
      _failAppend = false;
      throw StateError('append failed');
    }
    final gate = _appendGate;
    if (gate != null) {
      if (!appendReached.isCompleted) appendReached.complete();
      await gate.future;
    }
    await _inner.appendBytes(bytes);
  }

  @override
  Future<void> fsync() => _inner.fsync();

  @override
  Future<void> close() async {
    closes += 1;
    final gate = _closeGate;
    if (gate != null) {
      if (!closeReached.isCompleted) closeReached.complete();
      await gate.future;
    }
    await _inner.close();
  }
}

/// A [ZfaJournalStorage] whose [append] never completes until [gate] does,
/// modelling a stuck disk that an unbounded flush would hang on.
final class _HangingAppendStorage implements ZfaJournalStorage {
  _HangingAppendStorage(this.gate);

  final Future<void> gate;
  final InMemoryJournalStorage _inner = InMemoryJournalStorage();

  @override
  Future<void> append(ZfaWalRecord record) async {
    await gate;
    await _inner.append(record);
  }

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) => _inner.markCommitted(recordId, commitMetadata: commitMetadata);

  @override
  Future<List<ZfaWalRecord>> readUncommitted() => _inner.readUncommitted();

  @override
  Future<List<ZfaWalRecord>> readAll() => _inner.readAll();

  @override
  Future<void> compactThrough(int sequenceNumber) =>
      _inner.compactThrough(sequenceNumber);

  @override
  Future<int> maxSequence() => _inner.maxSequence();
}

/// A use case that stays in flight until [gate] completes, so a drain has
/// something to wait for.
final class _GatedUseCase extends ZfaUseCase<_Intent, String> {
  _GatedUseCase(this.gate);

  final Future<void> gate;

  @override
  Future<String> execute(_Intent intent, ZfaContext ctx) async {
    await gate;
    return 'ok:${intent.id}';
  }
}

/// A gated use case that reports when it starts and then fails, so a test can
/// queue journal work behind the dispatch's own append and still have the
/// dispatch settle without a commit queued behind that work.
final class _SignallingGatedUseCase extends ZfaUseCase<_Intent, String> {
  _SignallingGatedUseCase({required this.started, required this.gate});

  final Completer<void> started;
  final Future<void> gate;

  @override
  Future<String> execute(_Intent intent, ZfaContext ctx) async {
    if (!started.isCompleted) started.complete();
    await gate;
    throw NotFoundFailure.fromTrusted(
      code: 'gated_use_case',
      isRetryable: false,
      message: 'the gated use case settled after its gate',
    );
  }
}
