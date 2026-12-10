import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity`, so the sync
/// worker (ZFC-013, issue #110) is exercised without a codegen step.
final class Doc implements ZorphyEntityBase<String> {
  const Doc({required this.id, required this.title, required this.body});

  final String id;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is Doc &&
      other.id == id &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, title, body);

  @override
  String toString() => 'Doc($id, $title, $body)';
}

/// A patch over [Doc] whose `compose` merges the change maps — the algebra a
/// generated `<Entity>Patch` provides.
final class DocPatch implements ZorphyPatch<Doc> {
  const DocPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Doc apply(Doc target) => Doc(
    id: changes['id'] as String? ?? target.id,
    title: changes['title'] as String? ?? target.title,
    body: changes['body'] as String? ?? target.body,
  );

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) {
    final other = next as DocPatch;
    return DocPatch(<String, Object?>{...changes, ...other.changes});
  }

  @override
  ZorphyPatch<Doc> invert(Doc before) => const DocPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The codec bridging typed keys/patches and [ZfaOutboxEntry]'s wire maps.
final class DocOutboxCodec implements ZfaOutboxCodec<Doc, String> {
  const DocOutboxCodec();

  @override
  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> wire) {
    final id = wire['id'];
    if (id is! String) {
      return BoundaryErr<String>(
        targetType: 'String',
        violations: <FieldViolation>[
          FieldViolation(path: '/id', expected: 'String', actual: '$id'),
        ],
      );
    }
    return BoundaryOk<String>(id);
  }

  @override
  ZorphyBoundaryResult<ZorphyPatch<Doc>> decodePatch(
    Map<String, Object?> wire,
  ) => BoundaryOk<ZorphyPatch<Doc>>(DocPatch(Map<String, Object?>.from(wire)));

  @override
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Doc> patch) => patch.toWire();
}

/// An [ZfaOutboxStorage] that records the deliveries the drain performed.
///
/// `markDelivered` is the seam only `ZfaSyncOutbox.flush` calls in `lib/`, so a
/// recorded delivery is the behavioural proof — asserted here, never grepped —
/// that the library's `flush` really ran behind the worker's `tick()`.
final class RecordingOutboxStorage implements ZfaOutboxStorage {
  RecordingOutboxStorage(this._inner);

  final ZfaOutboxStorage _inner;

  /// Entry ids [ZfaSyncOutbox.flush] marked delivered, in call order.
  final List<String> deliveredEntryIds = <String>[];

  /// Every pending-set replacement, in call order.
  final List<List<ZfaOutboxEntry>> replacements = <List<ZfaOutboxEntry>>[];

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);

  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();

  @override
  Future<void> markDelivered(String entryId) {
    deliveredEntryIds.add(entryId);
    return _inner.markDelivered(entryId);
  }

  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) {
    replacements.add(entries);
    return _inner.replacePending(entries);
  }

  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
}

/// A [ClockService] backed by [ZfaVirtualClock]: `sleep` advances simulated
/// time instead of waiting, so a scheduling test runs with no real sleep.
final class VirtualClockService implements ClockService {
  VirtualClockService(this.clock);

  final ZfaVirtualClock clock;

  @override
  DateTime now() => clock.now;

  @override
  Future<void> sleep(Duration duration) async => clock.advance(duration);
}

ZfaSyncOutbox<Doc, String> newOutbox(ZfaOutboxStorage storage) =>
    ZfaSyncOutbox<Doc, String>(storage: storage, codec: const DocOutboxCodec());

ZorphyPatch<Doc> okPatch(Result<ZorphyPatch<Doc>, AppFailure> outcome) =>
    outcome.fold((p) => p, (f) => fail('expected Ok, got $f'));

AppFailure errFailure<T>(Result<T, AppFailure> outcome) =>
    outcome.fold((_) => fail('expected Err'), (f) => f);

void main() {
  group('ZfaSyncDrainPolicy', () {
    test('manual drains only on an explicit tick', () {
      const policy = ZfaSyncDrainPolicy.manual();
      expect(policy.interval, isNull);
      expect(policy.drainsOnEnqueue, isFalse);
      expect(policy.tickDelay, Duration.zero);
      expect(policy.retryDelay(3), Duration.zero);
    });

    test('onEnqueue drains as soon as an entry is queued', () {
      const policy = ZfaSyncDrainPolicy.onEnqueue();
      expect(policy.drainsOnEnqueue, isTrue);
      expect(policy.tickDelay, Duration.zero);
    });

    test('interval drains every interval of clock time', () {
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(seconds: 2),
      );
      expect(policy.interval, const Duration(seconds: 5));
      expect(policy.drainsOnEnqueue, isFalse);
      expect(policy.tickDelay, const Duration(seconds: 5));
      expect(policy.retryDelay(1), const Duration(seconds: 2));
      expect(policy.retryDelay(3), const Duration(seconds: 6));
    });

    test('a non-positive attempt waits nothing, so a mis-signed attempt cannot '
        'rewind the schedule', () {
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(seconds: 2),
      );
      expect(policy.retryDelay(0), Duration.zero);
      expect(policy.retryDelay(-3), Duration.zero);
    });

    test('is a value: equality, hashCode and toString follow the fields', () {
      // Built at run time (not `const`) so the two instances are distinct
      // objects: a canonicalized pair would short-circuit `identical` and leave
      // the field-by-field comparison unexecuted.
      final a = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(milliseconds: 2000),
      );
      final b = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(milliseconds: 2000),
      );
      final other = ZfaSyncDrainPolicy.interval(Duration(seconds: 5));
      expect(identical(a, b), isFalse);
      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
      // Same interval, different backoff: the last comparison decides.
      expect(a == other, isFalse);
      expect(
        ZfaSyncDrainPolicy.manual(),
        isNot(ZfaSyncDrainPolicy.onEnqueue()),
      );
      expect(a == a, isTrue);
      expect(a.toString(), contains('interval: 0:00:05.000000'));
      expect(const ZfaSyncDrainPolicy.manual().toString(), contains('manual'));
      expect(
        const ZfaSyncDrainPolicy.onEnqueue().toString(),
        contains('onEnqueue'),
      );
      expect(
        const ZfaSyncDrainPolicy.manual().hashCode,
        const ZfaSyncDrainPolicy.manual().hashCode,
      );
    });

    test('interval caps the retry wait at maxRetryDelay', () {
      // The attempt count is persisted, so an uncapped linear backoff drifts
      // toward days between attempts on a queue that keeps failing.
      const capped = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(seconds: 2),
        maxRetryDelay: Duration(seconds: 5),
      );
      expect(capped.retryDelay(1), const Duration(seconds: 2));
      expect(capped.retryDelay(2), const Duration(seconds: 4));
      expect(capped.retryDelay(3), const Duration(seconds: 5));
      expect(capped.retryDelay(100000), const Duration(seconds: 5));
      expect(capped.maxRetryDelay, const Duration(seconds: 5));

      // The cap is part of the value, so two policies that schedule differently
      // are not equal and do not share a hashCode.
      const uncapped = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(seconds: 2),
      );
      expect(uncapped.maxRetryDelay, isNull);
      expect(uncapped.retryDelay(3), const Duration(seconds: 6));
      expect(capped == uncapped, isFalse);
      expect(capped.toString(), contains('maxRetryDelay'));
      expect(uncapped.toString(), isNot(contains('maxRetryDelay')));
    });

    test('hashCode combines every field, in the declared order', () {
      // Pinned as an exact composition, not just "two equal policies share a
      // hash": a reordered `Object.hash` still keeps equal policies equal, so
      // only the value proves each of the four fields contributes its own slot.
      const policy = ZfaSyncDrainPolicy.interval(
        Duration(seconds: 5),
        retryBackoff: Duration(seconds: 2),
        maxRetryDelay: Duration(seconds: 9),
      );
      expect(
        policy.hashCode,
        Object.hash(
          const Duration(seconds: 5),
          false,
          const Duration(seconds: 2),
          const Duration(seconds: 9),
        ),
      );
    });
  });

  group('ZfaSyncWorker', () {
    test('one tick drains an enqueued patch and the storage records the '
        'delivery lib\'s flush performed', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        remotePatches: () async => <String, ZorphyPatch<Doc>>{},
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      expect(await outbox.pendingCount, 1);

      final outcome = await worker.tick();

      final merged = outcome.fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(merged.keys, <String>['d1']);
      final queued = (merged['d1']! as DocPatch).changes;
      expect(queued, <String, Object?>{'title': 'A'});
      // The patch the worker reports is the one durable storage was drained of.
      expect(await outbox.pendingCount, 0);
      expect(await outbox.isEmpty, isTrue);
      // `markDelivered` is only reachable through `ZfaSyncOutbox.flush`, so a
      // recorded delivery is the proof that lib's `.flush(` ran — an
      // assertion, not a grep over `lib/`.
      expect(storage.deliveredEntryIds, hasLength(1));
      // The id's key half is the canonical key digest (#150), not the key
      // values stringified: `id=d1` is now the scalar key's canonical text.
      expect(storage.deliveredEntryIds.single, endsWith('m{"id":s"d1"}'));
    });

    test('a failing flush keeps the pending set intact and returns the typed '
        'AppFailure instead of throwing', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        // A remote patch that diverges from the local one: the three-way merge
        // under `failOnConflict` is a typed conflict, never an exception.
        remotePatches: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'title': 'remote'}),
        },
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'local'}),
        requestId: 'r1',
      );
      final beforeTick = (await storage.readPending()).single;
      expect(beforeTick.attemptCount, 0);

      final outcome = await worker.tick();

      expect(outcome.isErr, isTrue);
      final failure = outcome.fold(
        (_) => fail('expected Err'),
        (failure) => failure,
      );
      expect(failure, isA<ConflictFailure>());
      expect(failure.isRetryable, isFalse);
      // Not one queued patch was lost: the entry is still pending, now carrying
      // the failed attempt's persisted retry state.
      expect(await outbox.pendingCount, 1);
      expect(storage.deliveredEntryIds, isEmpty);
      final afterTick = (await storage.readPending()).single;
      expect(afterTick.entryId, beforeTick.entryId);
      expect(afterTick.patchWire, beforeTick.patchWire);
      // A permanent failure gets no backoff: `isRetryable` is false, so nothing
      // is stamped and the queue stays due now. A stamped retry instant would
      // gate every healthy entry queued behind this one, because `flush` is
      // batch-atomic.
      expect(afterTick.attemptCount, 0);
      expect(afterTick.lastError, isNull);
      expect(afterTick.nextRetryAtMillis, isNull);
    });

    test('records the retry instant from the policy backoff for a transient '
        'failure and skips the queue until it is due', () async {
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      var offline = true;
      var remote = <String, ZorphyPatch<Doc>>{};
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        policy: const ZfaSyncDrainPolicy.interval(
          Duration(seconds: 5),
          retryBackoff: Duration(seconds: 10),
        ),
        // A transient failure: the failure the backoff exists for, and the only
        // kind `_stampRetry` schedules.
        remotePatches: () async {
          if (offline) {
            throw const NetworkFailure.fromTrusted(
              message: 'offline',
              isRetryable: true,
            );
          }
          return remote;
        },
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'local'}),
        requestId: 'r1',
      );

      expect(worker.policy.tickDelay, const Duration(seconds: 5));
      expect((await worker.tick()).isErr, isTrue);
      final afterFailure = (await storage.readPending()).single;
      expect(afterFailure.attemptCount, 1);
      expect(
        afterFailure.nextRetryAtMillis,
        clock.now().millisecondsSinceEpoch + 10000,
      );

      // Not due yet: the tick reports nothing flushed and loses nothing.
      offline = false;
      remote = <String, ZorphyPatch<Doc>>{};
      final skipped = await worker.tick();
      expect(skipped.isOk, isTrue);
      expect(
        skipped.fold((value) => value, (_) => fail('expected Ok')),
        isEmpty,
      );
      expect(await outbox.pendingCount, 1);
      expect(storage.deliveredEntryIds, isEmpty);

      // Once the backoff has elapsed on the clock the queue drains.
      clock.clock.advance(const Duration(seconds: 10));
      final drained = await worker.tick();
      expect(drained.isOk, isTrue);
      final merged = drained.fold((value) => value, (_) => fail('expected Ok'));
      expect(merged.keys, <String>['d1']);
      expect(await outbox.pendingCount, 0);
      expect(storage.deliveredEntryIds, hasLength(1));
    });

    test('scheduledTick waits on ClockService, so ZfaVirtualClock advances it '
        'with no real sleep', () async {
      final virtualClock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 1));
      final service = VirtualClockService(virtualClock);
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: service,
        policy: const ZfaSyncDrainPolicy.interval(Duration(minutes: 5)),
        remotePatches: () async => <String, ZorphyPatch<Doc>>{},
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final wallClockBefore = DateTime.now();
      final outcome = await worker.scheduledTick();
      final wallClockAfter = DateTime.now();

      expect(outcome.isOk, isTrue);
      // Simulated time moved by exactly the policy interval, the queue drained,
      // and no wall-clock second elapsed: the worker slept nowhere real.
      expect(virtualClock.elapsed, const Duration(minutes: 5));
      expect(await outbox.pendingCount, 0);
      expect(
        wallClockAfter.difference(wallClockBefore),
        lessThan(const Duration(seconds: 1)),
      );
    });

    test('a throwing storage is converted to a typed AppFailure, never '
        'rethrown to the caller', () async {
      final storage = RecordingOutboxStorage(ThrowingPendingStorage());
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        remotePatches: () async => <String, ZorphyPatch<Doc>>{},
      );

      final outcome = await worker.tick();

      expect(outcome.isErr, isTrue);
      expect(errFailure(outcome), isA<UnexpectedFailure>());
    });

    test('an empty outbox is a local read: the remote loader is never called '
        'on an idle tick', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      var remoteCalls = 0;
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        policy: const ZfaSyncDrainPolicy.interval(Duration(seconds: 5)),
        remotePatches: () async {
          remoteCalls++;
          return <String, ZorphyPatch<Doc>>{};
        },
      );

      final outcome = await worker.tick();

      expect(outcome.isOk, isTrue);
      expect(
        outcome.fold((value) => value, (_) => fail('expected Ok')),
        isEmpty,
      );
      // A scheduled tick fires on a timer whether or not anything is queued, so
      // an idle app must not issue one request per interval for nothing.
      expect(remoteCalls, 0);
      expect(storage.deliveredEntryIds, isEmpty);
    });

    test('the due instant is read after the remote load, so an entry that '
        'falls due during the fetch is still drained', () async {
      final virtualClock = ZfaVirtualClock(1);
      final clock = VirtualClockService(virtualClock);
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      // Due three simulated minutes from now…
      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis:
            virtualClock.nowMillis + const Duration(minutes: 3).inMilliseconds,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        // …and the load alone takes ten, so an instant read BEFORE it would
        // judge the entry premature and leave it queued for another interval.
        remotePatches: () async {
          virtualClock.advance(const Duration(minutes: 10));
          return <String, ZorphyPatch<Doc>>{};
        },
      );

      final outcome = await worker.tick();

      final merged = outcome.fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(merged.keys, <String>['d1']);
      expect(await outbox.pendingCount, 0);
      expect(storage.deliveredEntryIds, hasLength(1));
    });

    test('an onEnqueue policy drains as soon as an entry is queued, with no '
        'tick and no timer', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        policy: const ZfaSyncDrainPolicy.onEnqueue(),
        remotePatches: () async => <String, ZorphyPatch<Doc>>{},
      );
      addTearDown(worker.dispose);

      // No `tick()` anywhere: the enqueue itself is the drain trigger.
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await pumpEventQueue();

      expect(await outbox.pendingCount, 0);
      // The id's key half is the canonical key digest (#150), not the key
      // values stringified: `id=d1` is now the scalar key's canonical text.
      expect(storage.deliveredEntryIds.single, endsWith('m{"id":s"d1"}'));

      // The subscription dies with the worker, so an outbox that outlives it is
      // no longer drained behind the caller's back.
      worker.dispose();
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'r2',
      );
      await pumpEventQueue();
      expect(await outbox.pendingCount, 1);
      expect(storage.deliveredEntryIds, hasLength(1));
    });
  });

  group('ZfaSyncOutbox retry bookkeeping (#110)', () {
    test(
      'an enqueue stamps a fresh entry as attempt 0 and ready now',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        final entry = (await storage.readPending()).single;
        expect(entry.attemptCount, 0);
        expect(entry.nextRetryAtMillis, isNull);
        expect(entry.lastError, isNull);
        expect(await outbox.nextAttempt, 1);
      },
    );

    test('recordAttempt on an empty queue writes nothing', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 7,
      );
      expect(storage.replacements, isEmpty);
      expect(await outbox.pendingCount, 0);
    });

    test('nextAttempt is 0 on an empty queue and one past the highest attempt '
        'on a queued one', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      expect(await outbox.nextAttempt, 0);

      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'd1',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd1'},
          requestId: 'r1',
          patchWire: const <String, Object?>{'title': 'A'},
          createdAtMillis: 0,
          attemptCount: 2,
        ),
      );
      expect(await outbox.nextAttempt, 3);
    });

    test('a re-enqueue composes onto the queued patch and keeps its retry '
        'history', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 42,
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'r2',
      );

      final entry = (await storage.readPending()).single;
      expect(entry.patchWire, <String, Object?>{'title': 'A', 'body': 'B'});
      expect(entry.attemptCount, 1);
      expect(entry.lastError, 'offline');
      expect(entry.nextRetryAtMillis, 42);
    });

    test('recordAttempt increments every pending entry and stamps the retry '
        'instant and last error', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'r2',
      );

      await outbox.recordAttempt(
        failure: const StorageFailure.fromTrusted(
          message: 'disk',
          isRetryable: true,
        ),
        nextRetryAtMillis: 1000,
      );

      final pending = await storage.readPending();
      expect(pending, hasLength(2));
      for (final entry in pending) {
        expect(entry.attemptCount, 1);
        expect(entry.lastError, 'disk');
        expect(entry.nextRetryAtMillis, 1000);
      }
      expect(await outbox.nextAttempt, 2);
    });

    test('flush skips an entry whose retry instant has not arrived', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 500,
      );

      final premature = await outbox.flush(
        <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 499,
      );
      expect(premature.isOk, isTrue);
      expect(
        premature.fold((value) => value, (_) => fail('expected Ok')),
        isEmpty,
      );
      expect(await outbox.pendingCount, 1);

      final due = await outbox.flush(
        <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 500,
      );
      final merged = due.fold((value) => value, (_) => fail('expected Ok'));
      expect(merged.keys, <String>['d1']);
      expect(await outbox.pendingCount, 0);
    });

    test('a flush without dueAtMillis drains everything, due or not', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 999999,
      );

      final merged = await outbox.flush(<String, ZorphyPatch<Doc>>{});
      expect(
        merged.fold((value) => value, (f) => fail('expected Ok, got $f')).keys,
        <String>['d1'],
      );
      expect(await outbox.pendingCount, 0);
    });
  });
}

/// A [ZfaOutboxStorage] whose every read fails the way a broken handle would.
final class ThrowingPendingStorage implements ZfaOutboxStorage {
  @override
  Future<void> enqueue(ZfaOutboxEntry entry) async {}

  @override
  Future<List<ZfaOutboxEntry>> readPending() async =>
      throw StateError('handle closed');

  @override
  Future<void> markDelivered(String entryId) async {}

  @override
  Future<void> replacePending(List<ZfaOutboxEntry> entries) async {}

  @override
  Future<void> compactDelivered() async {}
}
