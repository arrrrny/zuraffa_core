import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/src/durable/sync/zfa_sync_drain_policy.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity`, so the sync
/// worker (ZFC-013, issue #110) is exercised without a codegen step.
final class Doc
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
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
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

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

  /// Every stamp [ZfaSyncOutbox.recordAttempt] performed, as the ids it named,
  /// in call order.
  final List<List<String>> stamps = <List<String>>[];

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);

  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);

  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);

  @override
  Future<void> markDelivered(String entryId) {
    deliveredEntryIds.add(entryId);
    return _inner.markDelivered(entryId);
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) {
    stamps.add(List<String>.of(entryIds));
    return _inner.stampAttempt(
      entryIds,
      attemptDelta: attemptDelta,
      nextRetryAtMillis: nextRetryAtMillis,
      lastError: lastError,
    );
  }

  @override
  Future<void> compactDelivered() => _inner.compactDelivered();

  @override
  Future<String?> loadCursor() => _inner.loadCursor();

  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);

  @override
  Future<void> clearCursor() => _inner.clearCursor();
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

/// A [ZfaSyncTransport] whose remote side is a closure — the seam the worker
/// drains against — recording every push it is handed.
///
/// [pushFailure] and [remoteFailure] make the transport fail at the one step a
/// test needs to fail, so a failure at the loader and a failure at the push are
/// told apart instead of collapsed into "the drain failed".
final class RecordingTransport implements ZfaSyncTransport<Doc, String> {
  RecordingTransport({
    Future<Map<String, ZorphyPatch<Doc>>> Function()? remote,
    this.pushFailure,
    this.remoteFailure,
    this.pushGate,
    this.remoteCursor,
    List<AppFailure> remoteFailures = const <AppFailure>[],
  }) : _remote = remote ?? (() async => <String, ZorphyPatch<Doc>>{}),
       _remoteFailures = List<AppFailure>.of(remoteFailures);

  final Future<Map<String, ZorphyPatch<Doc>>> Function() _remote;

  /// Failures [remotePatches] answers before it reads [_remote], consumed in
  /// call order: a stale-cursor test rejects the delta and lets the full pull
  /// succeed.
  final List<AppFailure> _remoteFailures;

  /// The cursors [remotePatches] was asked for, in call order (`null` is a
  /// full pull).
  final List<String?> requestedCursors = <String?>[];

  /// The idempotency keys [push] was handed, in call order.
  final List<String> idempotencyKeys = <String>[];

  /// The pulls [remotePatches] answered, in call order, so a test counts the
  /// keys a delta returned instead of trusting the worker's merge.
  final List<ZfaSyncPull<Doc, String>> pulls = <ZfaSyncPull<Doc, String>>[];

  /// The cursor [remotePatches] answers with, or `null` for a full answer.
  String? remoteCursor;

  /// A push waits on this before answering, so a test can hold a drain
  /// in flight and enqueue behind it.
  final Future<void>? pushGate;

  /// The failure [push] answers, or `null` when the push is accepted.
  final AppFailure? pushFailure;

  /// The failure [remotePatches] answers, or `null` to read [_remote].
  final AppFailure? remoteFailure;

  /// Every batch [push] was handed, in call order.
  final List<Map<String, ZorphyPatch<Doc>>> pushed =
      <Map<String, ZorphyPatch<Doc>>>[];

  @override
  Future<Result<ZfaSyncPull<Doc, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async {
    requestedCursors.add(cursor);
    if (_remoteFailures.isNotEmpty) {
      return Result<ZfaSyncPull<Doc, String>, AppFailure>.err(
        _remoteFailures.removeAt(0),
      );
    }
    final failure = remoteFailure;
    if (failure != null) {
      return Result<ZfaSyncPull<Doc, String>, AppFailure>.err(failure);
    }
    final pull = ZfaSyncPull<Doc, String>(
      patches: await _remote(),
      cursor: remoteCursor,
    );
    pulls.add(pull);
    return Result<ZfaSyncPull<Doc, String>, AppFailure>.ok(pull);
  }

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Doc>> patches, {
    required String idempotencyKey,
  }) async {
    pushed.add(patches);
    idempotencyKeys.add(idempotencyKey);
    final gate = pushGate;
    if (gate != null) await gate;
    final failure = pushFailure;
    return failure == null
        ? Result<void, AppFailure>.ok(null)
        : Result<void, AppFailure>.err(failure);
  }
}

/// A worker over [outbox] reading time from [clock] and draining against a
/// [RecordingTransport] wrapping [remotePatches].
///
/// The tests that only need a remote side use this; the ones that look at the
/// push build their own [_transport][RecordingTransport] and pass it.
ZfaSyncWorker<Doc, String> newWorker({
  required ZfaSyncOutbox<Doc, String> outbox,
  required ClockService clock,
  required Future<Map<String, ZorphyPatch<Doc>>> Function() remotePatches,
  ZfaSyncDrainPolicy policy = const ZfaSyncDrainPolicy.manual(),
}) => ZfaSyncWorker<Doc, String>(
  outbox: outbox,
  clock: clock,
  policy: policy,
  transport: RecordingTransport(remote: remotePatches),
);

ZfaSyncOutbox<Doc, String> newOutbox(ZfaOutboxStorage storage) =>
    ZfaSyncOutbox<Doc, String>(storage: storage, codec: const DocOutboxCodec());

ZorphyPatch<Doc> okPatch(Result<ZorphyPatch<Doc>, AppFailure> outcome) =>
    outcome.fold((p) => p, (f) => fail('expected Ok, got $f'));

AppFailure errFailure<T>(Result<T, AppFailure> outcome) =>
    outcome.fold((_) => fail('expected Err'), (f) => f);

// The outbox entry id encodes (entityType, requestId, key) as canonical JSON
// (issue #677); the key component is the key wire's own canonical JSON. This
// is the id mined for [keyWire] under [requestId] on [entityType] — the
// delivered id a flush of that entry must carry.
String expectedOutboxEntryId({
  required String entityType,
  required String requestId,
  required Map<String, Object?> keyWire,
}) => zfaPrincipalKeyWireDigest(<String, Object?>{
  'entityType': entityType,
  'requestId': requestId,
  'key': zfaPrincipalKeyWireDigest(keyWire),
});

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
      // only the value proves each of the five fields contributes its own slot.
      // The fifth is the backoff kind (#647): a linear and an exponential
      // policy with identical other fields are distinct values.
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
          ZfaSyncBackoffKind.linear,
        ),
      );
    });
  });

  group('ZfaSyncWorker', () {
    test('outbox exposes the exact outbox the worker was built with', () {
      final outbox = newOutbox(RecordingOutboxStorage(InMemoryOutboxStorage()));
      final worker = newWorker(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        remotePatches: () async => <String, ZorphyPatch<Doc>>{},
      );
      expect(worker.outbox, same(outbox));
    });

    test('one tick drains an enqueued patch and the storage records the '
        'delivery lib\'s flush performed', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final worker = newWorker(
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
      expect(merged.pushed.keys, <String>['d1']);
      final queued = (merged.pushed['d1']! as DocPatch).changes;
      expect(queued, <String, Object?>{'title': 'A'});
      // The patch the worker reports is the one durable storage was drained of.
      expect(await outbox.pendingCount, 0);
      expect(await outbox.isEmpty, isTrue);
      // `markDelivered` is only reachable through `ZfaSyncOutbox.flush`, so a
      // recorded delivery is the proof that lib's `.flush(` ran — an
      // assertion, not a grep over `lib/`.
      expect(storage.deliveredEntryIds, hasLength(1));
      expect(
        storage.deliveredEntryIds.single,
        expectedOutboxEntryId(
          entityType: 'Doc',
          requestId: 'r1',
          keyWire: const <String, Object?>{'id': 'd1'},
        ),
      );
    });

    test('a conflicting drain answers Ok with the conflict and keeps the '
        'pending set intact', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final worker = newWorker(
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

      // A conflict is an outcome with data, not a failure of the drain.
      expect(outcome.valueOrNull!.conflicts, hasLength(1));
      final tick = outcome.fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(tick.pushed, isEmpty);
      expect(tick.conflicts, hasLength(1));
      expect(tick.conflicts.single.failure, isA<ConflictFailure>());
      expect(tick.conflicts.single.failure.isRetryable, isFalse);
      // Not one queued patch was lost: the entry is still pending.
      expect(await outbox.pendingCount, 1);
      expect(storage.deliveredEntryIds, isEmpty);
      final afterTick = (await storage.readPending()).single;
      expect(afterTick.entryId, beforeTick.entryId);
      expect(afterTick.patchWire, beforeTick.patchWire);
      // A conflict is not a transport failure: nothing is stamped, so the
      // queue stays due now. A stamped retry instant would gate every healthy
      // entry queued behind this one, because the drain is batch-atomic.
      expect(afterTick.attemptCount, 0);
      expect(afterTick.lastError, isNull);
      expect(afterTick.nextRetryAtMillis, isNull);
    });

    test(
      'a conflicting key is surfaced typed while the clean keys still push',
      () async {
        final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
        final outbox = newOutbox(storage);
        final remote = <String, ZorphyPatch<Doc>>{
          'd3': const DocPatch(<String, Object?>{'title': 'R'}),
        };
        final transport = RecordingTransport(remote: () async => remote);
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );
        final seen = <ZfaSyncConflict<Doc, String>>[];
        final stop = worker.onConflict(seen.add);
        addTearDown(stop);

        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'body': 'B'}),
          requestId: 'r2',
        );
        await outbox.enqueue(
          'd3',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r3',
        );

        final tick = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected Ok, got $failure'),
        );

        // One value for one drain: the delivered patches AND the conflict.
        expect(tick.pushed.keys, unorderedEquals(<String>['d1', 'd2']));
        expect(tick.conflicts, hasLength(1));
        expect(tick.conflicts.single.failure, isA<ConflictFailure>());
        // The clean keys were pushed and retired despite the conflict.
        expect(transport.pushed, hasLength(1));
        expect(
          transport.pushed.single.keys,
          unorderedEquals(<String>['d1', 'd2']),
        );
        expect(storage.deliveredEntryIds, hasLength(2));
        expect(await outbox.pendingKeys, <String>['d3']);
        // The conflict reaches the caller typed: its key and both patches,
        // with no parsing of the failure message.
        expect(worker.lastConflicts, hasLength(1));
        final conflict = worker.lastConflicts.single;
        expect(conflict.key, 'd3');
        expect((conflict.local as DocPatch).changes, <String, Object?>{
          'title': 'L',
        });
        expect((conflict.remote as DocPatch).changes, <String, Object?>{
          'title': 'R',
        });
        expect(conflict.conflictingPaths, <String>['/title']);
        expect(seen, hasLength(1));
        expect(seen.single.key, 'd3');

        // A second tick over the same remote state reports the same conflict
        // again, pushes nothing further, and leaves the queue untouched.
        final again = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected Ok, got $failure'),
        );
        expect(again.pushed, isEmpty);
        expect(again.conflicts, hasLength(1));
        expect(transport.pushed, hasLength(1));
        expect(worker.lastConflicts.single.key, 'd3');
        expect(seen, hasLength(2));
        expect(await outbox.pendingCount, 1);
      },
    );

    test('a drain with three conflicts reports three, not the first', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'title': 'R1'}),
          'd2': const DocPatch(<String, Object?>{'title': 'R2'}),
          'd3': const DocPatch(<String, Object?>{'title': 'R3'}),
        },
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      for (final id in <String>['d1', 'd2', 'd3']) {
        await outbox.enqueue(
          id,
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r-$id',
        );
      }

      final tick = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );

      expect(tick.pushed, isEmpty);
      expect(<String>[
        for (final conflict in tick.conflicts) conflict.key,
      ], unorderedEquals(<String>['d1', 'd2', 'd3']));
      expect(worker.lastConflicts, hasLength(3));
      expect(await outbox.pendingCount, 3);
      expect(storage.deliveredEntryIds, isEmpty);
    });

    test('onConflict unsubscribe stops the notifications', () async {
      final outbox = newOutbox(RecordingOutboxStorage(InMemoryOutboxStorage()));
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'title': 'R'}),
        },
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      final seen = <ZfaSyncConflict<Doc, String>>[];
      final stop = worker.onConflict(seen.add);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'r1',
      );

      await worker.tick();
      expect(seen, hasLength(1));

      stop();
      await worker.tick();
      // The conflict is still recorded for the accessor, but the removed
      // listener is no longer called.
      expect(seen, hasLength(1));
      expect(worker.lastConflicts, hasLength(1));
    });

    test(
      'two listeners on one drain both fire, in registration order',
      () async {
        final outbox = newOutbox(
          RecordingOutboxStorage(InMemoryOutboxStorage()),
        );
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'title': 'R'}),
          },
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );
        final fired = <String>[];
        addTearDown(worker.onConflict((_) => fired.add('first')));
        addTearDown(worker.onConflict((_) => fired.add('second')));
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r1',
        );

        await worker.tick();
        expect(fired, <String>['first', 'second']);
      },
    );

    test(
      'a listener that unsubscribes inside its callback does not disturb the '
      'walk: the second listener still fires, and both rules hold next tick',
      () async {
        final outbox = newOutbox(
          RecordingOutboxStorage(InMemoryOutboxStorage()),
        );
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'title': 'R'}),
          },
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );
        final fired = <String>[];
        late void Function() stopFirst;
        stopFirst = worker.onConflict((conflict) {
          fired.add('first');
          // Removing itself mid-walk must not skip the listener queued behind
          // it: `_recordConflicts` walks a copy of the list.
          stopFirst();
        });
        final stopSecond = worker.onConflict((conflict) {
          fired.add('second');
        });
        addTearDown(stopSecond);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r1',
        );

        await worker.tick();
        expect(fired, <String>['first', 'second']);

        // The first listener stays removed on the following drain; the second
        // is still registered for it.
        await worker.tick();
        expect(fired, <String>['first', 'second', 'second']);
      },
    );

    test(
      'a drain that resolves only conflicts never calls the transport push',
      () async {
        final outbox = newOutbox(
          RecordingOutboxStorage(InMemoryOutboxStorage()),
        );
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'title': 'R'}),
          },
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r1',
        );

        final tick = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected tick Ok, got $failure'),
        );

        expect(tick.conflicts.single.failure, isA<ConflictFailure>());
        // Nothing clean resolved, so there is no batch to push: the
        // conflicting entry stayed queued and the transport was never handed
        // one.
        expect(transport.pushed, isEmpty);
        expect(await outbox.pendingCount, 1);
      },
    );

    test('a push failure with a conflict present answers the push failure and '
        'keeps the clean entries queued', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      const pushFailure = NetworkFailure.fromTrusted(
        message: 'push rejected',
        isRetryable: true,
      );
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        },
        pushFailure: pushFailure,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'r2',
      );

      final failure = errFailure(await worker.tick());

      // The rejected push is the outcome, not the conflict behind it.
      expect(failure, same(pushFailure));
      // The conflict was still recorded for the accessor...
      expect(worker.lastConflicts.single.key, 'd2');
      // ...and a rejected push retires nothing: both keys stay queued.
      expect(storage.deliveredEntryIds, isEmpty);
      expect(await outbox.pendingKeys, unorderedEquals(<String>['d1', 'd2']));
    });

    test(
      'a throwing listener does not abort the drain: the clean patch is still '
      'pushed and retired',
      () async {
        final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
        final outbox = newOutbox(storage);
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd2': const DocPatch(<String, Object?>{'title': 'R'}),
          },
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );
        worker.onConflict((conflict) {
          throw StateError('listener bug');
        });
        final seen = <String>[];
        final stop = worker.onConflict((conflict) {
          seen.add(conflict.key);
        });
        addTearDown(stop);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'r2',
        );

        final tick = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected tick Ok, got $failure'),
        );

        // The conflict is still reported beside the clean patch, and the
        // throwing listener did not stop the one behind it...
        expect(tick.conflicts.single.failure, isA<ConflictFailure>());
        expect(seen, <String>['d2']);
        // ...nor the push and retire of the clean key resolved beside it.
        expect(transport.pushed.single.keys, unorderedEquals(<String>['d1']));
        expect(storage.deliveredEntryIds, hasLength(1));
        expect(await outbox.pendingKeys, <String>['d2']);
      },
    );

    test('an undecodable queued key is a typed failure and retires nothing', () async {
      // `ZfaSyncOutbox.resolve` answers `Err` when a queued row cannot be
      // decoded, and the worker must pass that failure through instead of
      // pushing a partial batch: the entry was never resolved, so nothing may
      // be retired and the transport must not be called. That branch was the
      // only uncovered path in the worker (coverage 99.94%, issue #231).
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'bad-key',
          entityType: 'Doc',
          // `DocOutboxCodec.decodeKey` refuses a non-String id, which is what a
          // row written by an older wire format looks like at the boundary.
          entityKeyWire: const <String, Object?>{'id': 42},
          requestId: 'r-bad',
          patchWire: const <String, Object?>{'title': 'x'},
          createdAtMillis: 1,
          attemptCount: 0,
        ),
      );
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{},
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: newOutbox(storage),
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final failure = errFailure(await worker.tick());

      expect(failure, isA<BoundaryViolationFailure>());
      expect(transport.pushed, isEmpty);
      expect((await storage.readPending()).single.entryId, 'bad-key');
      expect(worker.lastConflicts, isEmpty);
    });

    test('lastConflicts is cleared by a tick without a conflict', () async {
      final outbox = newOutbox(RecordingOutboxStorage(InMemoryOutboxStorage()));
      final remote = <String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'R'}),
      };
      final transport = RecordingTransport(remote: () async => remote);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'r1',
      );

      await worker.tick();
      expect(worker.lastConflicts, hasLength(1));

      remote.clear();
      await worker.tick();
      expect(worker.lastConflicts, isEmpty);
    });

    test('records the retry instant from the policy backoff for a transient '
        'failure and skips the queue until it is due', () async {
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      var offline = true;
      var remote = <String, ZorphyPatch<Doc>>{};
      final worker = newWorker(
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
        skipped.fold((value) => value.pushed, (_) => fail('expected Ok')),
        isEmpty,
      );
      expect(await outbox.pendingCount, 1);
      expect(storage.deliveredEntryIds, isEmpty);

      // Once the backoff has elapsed on the clock the queue drains.
      clock.clock.advance(const Duration(seconds: 10));
      final drained = await worker.tick();
      expect(drained.valueOrNull!.conflicts, isEmpty);
      final merged = drained.fold(
        (value) => value.pushed,
        (_) => fail('expected Ok'),
      );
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
      final worker = newWorker(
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

      expect(outcome.valueOrNull!.pushed.keys, <String>['d1']);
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
      final worker = newWorker(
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
      final worker = newWorker(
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
        outcome.fold((value) => value.pushed, (_) => fail('expected Ok')),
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
      final worker = newWorker(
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
        (value) => value.pushed,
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
      final worker = newWorker(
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
      expect(
        storage.deliveredEntryIds.single,
        expectedOutboxEntryId(
          entityType: 'Doc',
          requestId: 'r1',
          keyWire: const <String, Object?>{'id': 'd1'},
        ),
      );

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

    test('an enqueue during an in-flight drain is drained once that drain '
        'ends, under onEnqueue (ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final gate = Completer<void>();
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{},
        pushGate: gate.future,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        policy: const ZfaSyncDrainPolicy.onEnqueue(),
        transport: transport,
      );
      addTearDown(worker.dispose);

      // The first enqueue starts a drain that blocks inside its push.
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await pumpEventQueue();
      expect(transport.pushed, hasLength(1));

      // The second enqueue lands while that drain is in flight. tick() answers
      // with the in-flight future, so the notification must be remembered and
      // drained after it instead of being swallowed: onEnqueue has no timer to
      // pick the entry up later.
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'r2',
      );
      gate.complete();
      await pumpEventQueue();

      expect(await outbox.pendingCount, 0);
      expect(storage.deliveredEntryIds, hasLength(2));
      expect(transport.pushed, hasLength(2));
    });

    test('an enqueue during a push is not blocked by the network wait '
        '(zuraffa_core#434)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final gate = Completer<void>();
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{},
        pushGate: gate.future,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      // The tick is held inside `_transport.push`, awaiting the network.
      final tick = worker.tick();
      await pumpEventQueue();
      expect(transport.pushed, hasLength(1));

      // A local edit still lands while the push is in flight: the
      // serialization tail covers local mutations, never the network call.
      await outbox
          .enqueue(
            'd1',
            const DocPatch(<String, Object?>{'body': 'B'}),
            requestId: 'r2',
          )
          .timeout(const Duration(seconds: 5));

      gate.complete();
      await tick;
      // The edit landed mid-push, so the retire left it pending.
      expect(await outbox.pendingCount, 1);
    });

    test('pushes the merged batch and retires it only after the push landed '
        '(ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
        },
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final outcome = await worker.tick();

      expect(
        outcome.fold(
          (value) => value.pushed.keys,
          (f) => fail('expected Ok, got $f'),
        ),
        <String>['d1'],
      );
      // The worker is the whole loop: it pushed the three-way merge, not the
      // local patch alone, so the caller has no second half to hand-write.
      final pushed = (transport.pushed.single['d1']! as DocPatch).changes;
      expect(pushed, <String, Object?>{'title': 'A', 'body': 'remote'});
      // Retiring happens after the push: the queue holds the entry until the
      // transport accepted it.
      expect(
        storage.deliveredEntryIds.single,
        expectedOutboxEntryId(
          entityType: 'Doc',
          requestId: 'r1',
          keyWire: const <String, Object?>{'id': 'd1'},
        ),
      );
      expect(await outbox.pendingCount, 0);
    });

    test('a rejected push stamps retry state and keeps every patch queued '
        '(ZFC-C1, #153)', () async {
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport(
        pushFailure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        policy: const ZfaSyncDrainPolicy.interval(
          Duration(seconds: 5),
          retryBackoff: Duration(seconds: 10),
        ),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final failure = errFailure(await worker.tick());

      expect(failure, isA<NetworkFailure>());
      expect(transport.pushed, hasLength(1));
      // A push that failed is a retry, not a quiet drop: the store was never
      // told the batch was delivered, and the entry carries the backoff.
      expect(storage.deliveredEntryIds, isEmpty);
      expect(await outbox.pendingCount, 1);
      final queued = (await storage.readPending()).single;
      expect(queued.patchWire, <String, Object?>{'title': 'A'});
      expect(queued.attemptCount, 1);
      expect(queued.lastError, 'offline');
      expect(
        queued.nextRetryAtMillis,
        clock.now().millisecondsSinceEpoch + 10000,
      );

      // The retry loop closes: once the instant arrives the same entry drains
      // and retires, with nothing left behind.
      clock.clock.advance(const Duration(seconds: 10));
      final retried = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        transport: RecordingTransport(),
      );
      expect(
        (await retried.tick()).fold((_) => true, (f) => fail('got $f')),
        isTrue,
      );
      expect(storage.deliveredEntryIds, hasLength(1));
      expect(await outbox.pendingCount, 0);
    });

    test('a non-retryable push failure is surfaced immediately and left due '
        'now (ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(
          pushFailure: ConflictFailure.fromTrusted(
            message: 'rejected',
            code: 'sync.rejected',
            isRetryable: false,
          ),
        ),
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final failure = errFailure(await worker.tick());

      expect(failure, isA<ConflictFailure>());
      expect(failure.isRetryable, isFalse);
      // A permanent failure gets no backoff — it needs a local decision, not a
      // longer wait that would gate every entry behind it.
      expect(storage.deliveredEntryIds, isEmpty);
      final queued = (await storage.readPending()).single;
      expect(queued.attemptCount, 0);
      expect(queued.nextRetryAtMillis, isNull);
      expect(queued.lastError, isNull);
    });

    test('a transport that cannot say what the server holds stamps retry '
        'state without retiring a patch (ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport(
        remoteFailure: const NetworkFailure.fromTrusted(
          message: 'gateway',
          isRetryable: true,
        ),
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final failure = errFailure(await worker.tick());

      expect(failure, isA<NetworkFailure>());
      // The loop stops at the loader: nothing was merged, so nothing is pushed.
      expect(transport.pushed, isEmpty);
      expect(storage.deliveredEntryIds, isEmpty);
      final queued = (await storage.readPending()).single;
      expect(queued.attemptCount, 1);
      expect(queued.lastError, 'gateway');
    });

    test('concurrent ticks share one drain instead of interleaving their '
        'stamps (ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final gate = Completer<void>();
      var reads = 0;
      final transport = RecordingTransport(
        remote: () async {
          reads++;
          await gate.future;
          return <String, ZorphyPatch<Doc>>{};
        },
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final first = worker.tick();
      final second = worker.tick();
      // The second caller awaits the drain already running: it is the same
      // future, not a parallel drain of the same queue.
      expect(identical(first, second), isTrue);
      gate.complete();
      final outcomes = await Future.wait(<Future<Object?>>[first, second]);

      expect(outcomes, hasLength(2));
      expect(reads, 1);
      expect(transport.pushed, hasLength(1));
      expect(storage.deliveredEntryIds, hasLength(1));
    });

    test('two workers may share one transport and tick concurrently '
        '(ZFC-C1, #153)', () async {
      final clock = VirtualClockService(ZfaVirtualClock(1));
      final storageA = RecordingOutboxStorage(InMemoryOutboxStorage());
      final storageB = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outboxA = newOutbox(storageA);
      final outboxB = newOutbox(storageB);
      // One remote, two queues: what a generated coordinator composes workers
      // over. A failure stamps each queue on its own.
      final transport = RecordingTransport(
        pushFailure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
      );
      final workerA = ZfaSyncWorker<Doc, String>(
        outbox: outboxA,
        clock: clock,
        transport: transport,
      );
      final workerB = ZfaSyncWorker<Doc, String>(
        outbox: outboxB,
        clock: clock,
        transport: transport,
      );
      await outboxA.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'ra',
      );
      await outboxB.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'rb',
      );

      final outcomes = await Future.wait(<Future<Object?>>[
        workerA.tick(),
        workerB.tick(),
      ]);

      expect(outcomes, hasLength(2));
      expect(transport.pushed, hasLength(2));
      // Each worker stamped exactly the queue it owns, once: an interleaved
      // stamp would show two attempts on one entry and none on the other.
      final a = (await storageA.readPending()).single;
      final b = (await storageB.readPending()).single;
      expect(a.attemptCount, 1);
      expect(b.attemptCount, 1);
      expect(a.lastError, 'offline');
      expect(b.lastError, 'offline');
      expect(storageA.deliveredEntryIds, isEmpty);
      expect(storageB.deliveredEntryIds, isEmpty);
      // Neither queue holds the other's patch.
      expect(a.patchWire, <String, Object?>{'title': 'A'});
      expect(b.patchWire, <String, Object?>{'title': 'B'});
    });

    test('a page bounded tick drains only the due head of the queue '
        '(ZFC-C1, #153)', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      // A ticking creation stamp, so FIFO order is the enqueue order instead of
      // three entries that tie on the wall clock.
      var createdAt = 0;
      final outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
        createdAtMillis: () => createdAt++,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(),
        pageSize: 2,
      );
      for (final id in <String>['d1', 'd2', 'd3']) {
        await outbox.enqueue(
          id,
          DocPatch(<String, Object?>{'title': id}),
          requestId: 'req-$id',
        );
      }

      final firstPage = await worker.tick();

      // Two entries leave the queue and one waits: a queue of thousands drains
      // in bounded pages instead of one unbounded decode.
      expect(
        firstPage.fold((tick) => tick.pushed.keys.toList(), (f) => fail('$f')),
        <String>['d1', 'd2'],
      );
      expect(await outbox.pendingCount, 1);
      final secondPage = await worker.tick();
      expect(
        secondPage.fold((tick) => tick.pushed.keys.toList(), (f) => fail('$f')),
        <String>['d3'],
      );
      expect(await outbox.pendingCount, 0);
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
      expect(storage.stamps, isEmpty);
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
        premature.fold((value) => value.pushed, (_) => fail('expected Ok')),
        isEmpty,
      );
      expect(await outbox.pendingCount, 1);

      final due = await outbox.flush(
        <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 500,
      );
      final merged = due.fold(
        (value) => value.pushed,
        (_) => fail('expected Ok'),
      );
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
        merged
            .fold((value) => value.pushed, (f) => fail('expected Ok, got $f'))
            .keys,
        <String>['d1'],
      );
      expect(await outbox.pendingCount, 0);
    });
  });

  group('ZfaSyncWorker cursor and idempotent push', () {
    test('a tick after a committed cursor pulls a delta from that cursor', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.saveCursor('base-1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
          'd2': const DocPatch(<String, Object?>{'body': 'remote-2'}),
        },
        remoteCursor: 'base-2',
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final result = await worker.tick();

      expect(result.valueOrNull!.pushed.keys, <String>['d1']);
      // The committed base is the delta's only argument ...
      expect(transport.requestedCursors, <String?>['base-1']);
      // ... and the answer is the delta's two keys, not the whole remote state.
      expect(transport.pulls.single.patches, hasLength(2));
      // The new base is committed once the batch it covers was retired.
      expect(await outbox.loadCursor(), 'base-2');
    });

    test('a cursor commit that fails after a successful push and retire still '
        'returns the tick carrying the pushed count (issue #909)', () async {
      final sink = RecordingTelemetrySink();
      final storage = FailingCursorOnce(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{},
        remoteCursor: 'base-2',
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        telemetry: sink,
      );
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

      final tick = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );

      // Both patches were pushed and retired; only the cursor commit
      // failed. The tick must carry them — the bug dropped this as a bare
      // `Err`, which the coordinator reported as `delivered: 0`.
      expect(tick.pushed.keys, unorderedEquals(<String>['d1', 'd2']));
      expect(tick.pushed, hasLength(2));
      expect(
        transport.pushed.single.keys,
        unorderedEquals(<String>['d1', 'd2']),
      );
      // The cursor-commit failure is surfaced on the telemetry span (issue
      // #909): the record carries the error status and the pushed count.
      final record = sink.records.singleWhere(
        (r) => r.name == 'zfa.sync.cursor_commit_failed',
      );
      expect(record.status, TelemetryStatus.error);
      expect(record.attributes['pushed'], 2);
    });

    test(
      'a failed cursor clear after a successful push and retire still returns '
      'the tick carrying the pushed count (issue #909)',
      () async {
        final sink = RecordingTelemetrySink();
        final storage = FailingCursorOnce(InMemoryOutboxStorage());
        final outbox = newOutbox(storage);
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{},
          remoteCursor: null, // a full pull: the commit is a clearCursor
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
          telemetry: sink,
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );

        final tick = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected Ok, got $failure'),
        );

        expect(tick.pushed.keys, unorderedEquals(<String>['d1']));
        expect(tick.pushed, hasLength(1));
        expect(transport.pushed.single.keys, unorderedEquals(<String>['d1']));
        // The cursor-clear failure is surfaced on the telemetry span too.
        final record = sink.records.singleWhere(
          (r) => r.name == 'zfa.sync.cursor_commit_failed',
        );
        expect(record.status, TelemetryStatus.error);
        expect(record.attributes['pushed'], 1);
      },
    );

    test(
      'a crash between push and retire replays the same idempotency key',
      () async {
        final inner = InMemoryOutboxStorage();
        final storage = RetireCrashesOnce(inner);
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.saveCursor('base-1');
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
          },
          remoteCursor: 'base-2',
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );

        // The process dies after the push was accepted but before the retire.
        final crashed = await worker.tick();
        expect(crashed.isErr, isTrue);
        expect(transport.idempotencyKeys, hasLength(1));
        expect(await outbox.pendingCount, 1);
        expect(await outbox.loadCursor(), 'base-1');

        // The replay pushes the same batch under the SAME key (the server
        // answers its stored result) and only then retires and advances.
        final replayed = await worker.tick();
        expect(replayed.valueOrNull!.pushed.keys, <String>['d1']);
        expect(transport.idempotencyKeys, hasLength(2));
        expect(transport.idempotencyKeys[1], transport.idempotencyKeys[0]);
        expect(await outbox.pendingCount, 0);
        expect(await outbox.loadCursor(), 'base-2');
      },
    );

    test(
      'a rejected cursor does one full pull and commits a fresh cursor',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.saveCursor('stale-base');
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
          },
          remoteCursor: 'fresh-base',
          remoteFailures: <AppFailure>[
            const SyncCursorRejectedFailure.fromTrusted(
              message: 'base gone',
              isRetryable: false,
            ),
          ],
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );

        final result = await worker.tick();

        expect(result.valueOrNull!.pushed.keys, <String>['d1']);
        // Exactly one rejected delta, then exactly one full pull.
        expect(transport.requestedCursors, <String?>['stale-base', null]);
        expect(await outbox.loadCursor(), 'fresh-base');
        expect(await outbox.pendingCount, 0);
      },
    );

    test('a full pull that is rejected too surfaces the failure', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.saveCursor('stale-base');
      final transport = RecordingTransport(
        remoteFailures: <AppFailure>[
          const SyncCursorRejectedFailure.fromTrusted(
            message: 'base gone',
            isRetryable: false,
          ),
          const SyncCursorRejectedFailure.fromTrusted(
            message: 'still gone',
            isRetryable: false,
          ),
        ],
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final result = await worker.tick();

      expect(result.isErr, isTrue);
      expect(transport.requestedCursors, <String?>['stale-base', null]);
      // The stale base stays committed as the batch's key base until the batch
      // retires: a replay after a crash must re-send the same idempotency key.
      expect(await outbox.loadCursor(), 'stale-base');
      // A non-retryable rejection is not stamped into a backoff.
      final entry = (await storage.readPending()).single;
      expect(entry.attemptCount, 0);
    });

    test('the idempotency key is canonical over request ids and cursor', () {
      expect(
        zfaSyncIdempotencyKey(<String>['r1', 'r2'], 'c1'),
        'm{"cursor":s"c1","requestIds":l[s"r1",s"r2"]}',
      );
      expect(
        zfaSyncIdempotencyKey(<String>['r1', 'r2'], 'c2'),
        isNot(zfaSyncIdempotencyKey(<String>['r1', 'r2'], 'c1')),
      );
      expect(
        zfaSyncIdempotencyKey(<String>['r2'], 'c1'),
        isNot(zfaSyncIdempotencyKey(<String>['r1'], 'c1')),
      );
      expect(
        zfaSyncIdempotencyKey(<String>[], null),
        'm{"cursor":n,"requestIds":l[]}',
      );
    });

    test(
      'the idempotency key does not depend on the drain order of the ids',
      () {
        // `_fifo` orders by `createdAtMillis` alone and `List.sort` is not
        // stable, so equal timestamps can swap entries across a restart or a
        // backend: the key must not change with them.
        expect(
          zfaSyncIdempotencyKey(<String>['r2', 'r1'], 'c1'),
          zfaSyncIdempotencyKey(<String>['r1', 'r2'], 'c1'),
        );
      },
    );

    test('a rejected cursor is not retried when there was no base', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      final transport = RecordingTransport(
        remoteFailures: <AppFailure>[
          const SyncCursorRejectedFailure.fromTrusted(
            message: 'no base to reject',
            isRetryable: false,
          ),
        ],
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final result = await worker.tick();

      expect(result.isErr, isTrue);
      // With no base there is nothing to clear: exactly one pull, never a
      // second full one in the same tick.
      expect(transport.requestedCursors, <String?>[null]);
    });

    test('a cursorless answer clears the committed base', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.saveCursor('base-1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
        },
        // No cursor: the server cannot resume, so the next pull is full too.
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final result = await worker.tick();

      expect(result.valueOrNull!.pushed.keys, <String>['d1']);
      expect(await outbox.loadCursor(), isNull);
    });

    test(
      'a replay after a rejected base keeps the base as its idempotency key',
      () async {
        final inner = InMemoryOutboxStorage();
        final storage = RetireCrashesOnce(inner);
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.saveCursor('base-1');
        final firstTransport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
          },
          remoteCursor: 'base-2',
        );
        final firstWorker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: firstTransport,
        );

        // The process dies after the push was accepted but before the retire.
        final crashed = await firstWorker.tick();
        expect(crashed.isErr, isTrue);
        expect(await outbox.loadCursor(), 'base-1');

        // The replay's delta is rejected, so it does one full pull: the batch
        // is pushed under the SAME key as the crashed attempt, so the server
        // answers its stored result instead of applying the patches twice.
        final secondTransport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
          },
          remoteCursor: 'base-2',
          remoteFailures: <AppFailure>[
            const SyncCursorRejectedFailure.fromTrusted(
              message: 'base gone',
              isRetryable: false,
            ),
          ],
        );
        final secondWorker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(2)),
          transport: secondTransport,
        );

        final replayed = await secondWorker.tick();

        expect(replayed.valueOrNull!.pushed.keys, <String>['d1']);
        expect(secondTransport.requestedCursors, <String?>['base-1', null]);
        expect(
          secondTransport.idempotencyKeys.single,
          firstTransport.idempotencyKeys.single,
        );
        expect(await outbox.pendingCount, 0);
        expect(await outbox.loadCursor(), 'base-2');
      },
    );

    test(
      'a retire that leaves an entry pending does not advance the cursor',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await outbox.saveCursor('base-1');
        final gate = Completer<void>();
        var remoteCalls = 0;
        final transport = RecordingTransport(
          remote: () async {
            remoteCalls++;
            // The drain requested by the mid-push enqueue must fail, so the
            // tick's final cursor shows whether the first retire advanced it.
            if (remoteCalls > 1) throw StateError('the replay pull failed');
            return <String, ZorphyPatch<Doc>>{
              'd1': const DocPatch(<String, Object?>{'body': 'remote'}),
            };
          },
          remoteCursor: 'base-2',
          pushGate: gate.future,
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          policy: const ZfaSyncDrainPolicy.onEnqueue(),
          transport: transport,
        );
        addTearDown(worker.dispose);

        final ticking = worker.tick();
        await pumpEventQueue();
        expect(transport.pushed, hasLength(1));
        // The enqueue composes onto the entry the push carried: the retire must
        // leave it pending and the cursor must not move past its remote delta.
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'B'}),
          requestId: 'r2',
        );
        gate.complete();
        final result = await ticking;

        expect(result.isErr, isTrue);
        expect(await outbox.loadCursor(), 'base-1');
        expect(await outbox.pendingCount, 1);
      },
    );

    test('a mixed clean + conflicting drain leaves the pull cursor at its base '
        '(issue #627)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'r2',
      );
      await storage.saveCursorFor('Doc', 'c1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          // d1 is clean: the remote touches a path the local edit does not.
          'd1': const DocPatch(<String, Object?>{'body': 'X'}),
          // d2 diverges on /title: a failOnConflict conflict, left queued.
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        },
        remoteCursor: 'c2',
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final tick = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );

      // The clean key pushed and retired ...
      expect(tick.pushed.keys, <String>['d1']);
      expect(transport.pushed.single.keys, <String>['d1']);
      // ... the conflicting key stayed queued ...
      expect(tick.conflicts, hasLength(1));
      expect(tick.conflicts.single.key, 'd2');
      expect(await outbox.pendingKeys, <String>['d2']);
      // ... and the cursor must NOT have advanced past d2's remote delta:
      // the old code retired the clean entries, saw `retired == true`, and
      // moved the cursor to c2, silently skipping d2's remote patch on the
      // next pull.
      expect(await storage.loadCursorFor('Doc'), 'c1');
    });

    test('a mixed drain whose pull is cursorless leaves the committed cursor '
        'intact (issue #627)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'r2',
      );
      await storage.saveCursorFor('Doc', 'c1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'X'}),
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        },
        // A full pull the server cannot resume from: its cursor is null.
        remoteCursor: null,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final tick = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );

      expect(tick.pushed.keys, <String>['d1']);
      expect(tick.conflicts.single.key, 'd2');
      expect(await outbox.pendingKeys, <String>['d2']);
      // The committed base c1 must survive: the old code saw `retired ==
      // true` and, finding a cursorless pull, CLEARED the cursor — dropping
      // the base the queued d2 must be merged against.
      expect(await storage.loadCursorFor('Doc'), 'c1');
    });

    test(
      'a clean-only drain still advances the pull cursor (negative control)',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        await storage.saveCursorFor('Doc', 'c1');
        final transport = RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'X'}),
          },
          remoteCursor: 'c2',
        );
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
        );

        final tick = (await worker.tick()).fold(
          (value) => value,
          (failure) => fail('expected Ok, got $failure'),
        );

        expect(tick.pushed.keys, <String>['d1']);
        expect(tick.conflicts, isEmpty);
        expect(await outbox.pendingCount, 0);
        expect(await storage.loadCursorFor('Doc'), 'c2');
      },
    );

    test('a clean-only drain with a cursorless pull still clears the cursor '
        '(negative control)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      await storage.saveCursorFor('Doc', 'c1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'X'}),
        },
        // No cursor: a full pull the server cannot resume from.
        remoteCursor: null,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );

      final tick = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );

      expect(tick.pushed.keys, <String>['d1']);
      expect(tick.conflicts, isEmpty);
      // Nothing is queued, so the cursorless full pull may reset the base.
      expect(await storage.loadCursorFor('Doc'), isNull);
    });

    test('a pageSize-bounded drain that leaves entries queued does not advance '
        'the pull cursor (issue #627)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{
            'd1': const DocPatch(<String, Object?>{'body': 'X'}),
            'd2': const DocPatch(<String, Object?>{'body': 'Y'}),
            'd3': const DocPatch(<String, Object?>{'body': 'Z'}),
          },
          remoteCursor: 'c2',
        ),
        pageSize: 2,
      );
      for (final id in <String>['d1', 'd2', 'd3']) {
        await outbox.enqueue(
          id,
          DocPatch(<String, Object?>{'title': id}),
          requestId: 'r-$id',
        );
      }
      await storage.saveCursorFor('Doc', 'c1');

      final first = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(first.pushed.keys, <String>['d1', 'd2']);
      expect(await outbox.pendingKeys, <String>['d3']);
      // Two of three drained, one left queued: the old code advanced to c2
      // and would have dropped d3's remote patch on the next pull.
      expect(await storage.loadCursorFor('Doc'), 'c1');

      final second = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(second.pushed.keys, <String>['d3']);
      expect(await outbox.pendingCount, 0);
      // The queue is empty now, so the base the last drain covered may
      // advance.
      expect(await storage.loadCursorFor('Doc'), 'c2');
    });

    test('a drain that leaves a not-due entry queued does not advance the pull '
        'cursor (issue #627)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      final clock = VirtualClockService(ZfaVirtualClock(1));
      await outbox.enqueue(
        'a',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'ra',
      );
      // b carries a future retry instant: the due filter leaves it queued
      // while the due batch drains.
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'rb',
          entityType: 'Doc',
          entityKeyWire: <String, Object?>{'id': 'b'},
          requestId: 'rb',
          patchWire: <String, Object?>{'title': 'B'},
          createdAtMillis: 2,
          nextRetryAtMillis:
              clock.now().millisecondsSinceEpoch +
              const Duration(hours: 1).inMilliseconds,
        ),
      );
      await storage.saveCursorFor('Doc', 'c1');
      final transport = RecordingTransport(
        remote: () async => <String, ZorphyPatch<Doc>>{
          'a': const DocPatch(<String, Object?>{'body': 'X'}),
          'b': const DocPatch(<String, Object?>{'body': 'Y'}),
        },
        remoteCursor: 'c2',
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: clock,
        transport: transport,
      );

      final first = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(first.pushed.keys, <String>['a']);
      expect(await outbox.pendingKeys, <String>['b']);
      // b was still queued (not due), so advancing to c2 would drop b's
      // remote patch: the old code advanced anyway.
      expect(await storage.loadCursorFor('Doc'), 'c1');

      clock.clock.advance(const Duration(hours: 2));
      final second = (await worker.tick()).fold(
        (value) => value,
        (failure) => fail('expected Ok, got $failure'),
      );
      expect(second.pushed.keys, <String>['b']);
      expect(await outbox.pendingCount, 0);
      expect(await storage.loadCursorFor('Doc'), 'c2');
    });
  });

  group('ZfaSyncWorker.drainAndClose', () {
    test('an idle worker drains at once', () async {
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: newOutbox(InMemoryOutboxStorage()),
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(),
      );
      expect(
        await worker.drainAndClose(const Duration(seconds: 1)),
        ZfaDrainOutcome.drained,
      );
    });

    test('waits for the drain in flight', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final gate = Completer<void>();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(pushGate: gate.future),
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      final tick = worker.tick();
      await Future<void>.delayed(Duration.zero);

      var drained = false;
      final drain = worker.drainAndClose(const Duration(seconds: 5)).then((
        outcome,
      ) {
        drained = true;
        return outcome;
      });
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(drained, isFalse, reason: 'the drain is still pushing');

      gate.complete();
      await tick;
      expect(await drain, ZfaDrainOutcome.drained);
    });

    test('a drain outliving the budget times out', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final gate = Completer<void>();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(pushGate: gate.future),
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      final tick = worker.tick();
      await Future<void>.delayed(Duration.zero);

      expect(
        await worker.drainAndClose(const Duration(milliseconds: 10)),
        ZfaDrainOutcome.timedOut,
      );
      gate.complete();
      await tick;
    });

    test('a closed worker refuses a later tick without draining', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final transport = RecordingTransport();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      expect(
        await worker.drainAndClose(const Duration(seconds: 1)),
        ZfaDrainOutcome.drained,
      );

      final refused = await worker.tick();
      expect(refused.isErr, isTrue);
      expect(refused.errorOrNull!.code, 'sync.worker.closed');
      expect(transport.requestedCursors, isEmpty, reason: 'no pull happened');
      expect(transport.idempotencyKeys, isEmpty, reason: 'no push happened');
      expect(await outbox.pendingCount, 1, reason: 'the entry stays queued');
    });
  });

  group('ZfaSyncWorker telemetry', () {
    test('a tick emits one span with the pushed and conflict counts', () async {
      final sink = RecordingTelemetrySink();
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage);
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: RecordingTransport(
          remote: () async => <String, ZorphyPatch<Doc>>{},
        ),
        telemetry: sink,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      final outcome = await worker.tick();
      expect(outcome.valueOrNull!.pushed.keys, <String>['d1']);
      final record = sink.records.single;
      expect(record.name, 'zfa.sync.tick');
      expect(record.traceId, 'zfa.sync');
      expect(record.kind, TelemetrySignalKind.span);
      expect(record.status, TelemetryStatus.ok);
      expect(record.attributes['pushed'], 1);
      expect(record.attributes['conflicts'], 0);
      expect(record.durationMicros, isNotNull);
    });

    test(
      'a failed tick is an error span, and no telemetry is a no-op',
      () async {
        final sink = RecordingTelemetrySink();
        final outbox = newOutbox(InMemoryOutboxStorage());
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: RecordingTransport(
            remote: () async => <String, ZorphyPatch<Doc>>{},
            remoteFailure: UnexpectedFailure(
              message: 'boom',
              isRetryable: false,
            ),
          ),
          telemetry: sink,
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );
        final outcome = await worker.tick();
        expect(outcome.isErr, isTrue);
        final record = sink.records.single;
        expect(record.status, TelemetryStatus.error);
        expect(record.attributes['pushed'], 0);
        expect(record.attributes['conflicts'], 0);

        final quiet = ZfaSyncWorker<Doc, String>(
          outbox: newOutbox(InMemoryOutboxStorage()),
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: RecordingTransport(
            remote: () async => <String, ZorphyPatch<Doc>>{},
          ),
        );
        expect((await quiet.tick()).valueOrNull!.pushed, isEmpty);
        expect(sink.records, hasLength(1));
      },
    );
  });
  group('ZfaSyncWorker connectivity', () {
    test('an offline link pauses the drain without a transport call or a '
        'retry stamp', () async {
      final storage = RecordingOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage);
      final transport = RecordingTransport();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: connectivity,
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final outcome = await worker.tick();

      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull!.code, 'sync_paused_offline');
      expect(transport.requestedCursors, isEmpty);
      expect(transport.pushed, isEmpty);
      expect(await outbox.pendingCount, 1);
      final entry = (await storage.readPending()).single;
      expect(entry.attemptCount, 0, reason: 'a pause spends no retry budget');
      expect(entry.nextRetryAtMillis, isNull);
    });

    test('a captive portal pauses like offline', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final transport = RecordingTransport();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: ZfaConnectivityService(
          initial: ZfaConnectivityState.captivePortal,
        ),
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final outcome = await worker.tick();

      expect(outcome.errorOrNull!.code, 'sync_paused_offline');
      expect(transport.pushed, isEmpty);
    });

    test('reconnecting flushes the queue a pause skipped', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final transport = RecordingTransport();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: connectivity,
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      expect((await worker.tick()).isErr, isTrue);

      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      expect(await outbox.pendingCount, 0);
      expect(transport.pushed, hasLength(1));
    });

    test(
      'a drain already in flight is answered even after going offline',
      () async {
        final outbox = newOutbox(InMemoryOutboxStorage());
        final gate = Completer<void>();
        final transport = RecordingTransport(pushGate: gate.future);
        final connectivity = ZfaConnectivityService();
        final worker = ZfaSyncWorker<Doc, String>(
          outbox: outbox,
          clock: VirtualClockService(ZfaVirtualClock(1)),
          transport: transport,
          connectivity: connectivity,
        );
        addTearDown(worker.dispose);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'r1',
        );

        final running = worker.tick();
        await pumpEventQueue();
        connectivity.update(ZfaConnectivityState.offline);
        final second = worker.tick();
        expect(identical(second, running), isTrue);

        gate.complete();
        expect((await running).valueOrNull!.pushed.keys, <String>['d1']);
        expect(await outbox.pendingCount, 0);
      },
    );

    test('a requested follow-up drain does not run while offline', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final gate = Completer<void>();
      final transport = RecordingTransport(pushGate: gate.future);
      final connectivity = ZfaConnectivityService();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: connectivity,
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      final running = worker.tick();
      await pumpEventQueue();
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'r2',
      );
      // A reconnect asks for a follow-up drain while this one is in flight...
      connectivity.update(ZfaConnectivityState.offline);
      connectivity.update(ZfaConnectivityState.wifi);
      // ...and the link drops again before the current drain ends.
      connectivity.update(ZfaConnectivityState.offline);

      gate.complete();
      await running;

      expect(
        transport.requestedCursors,
        hasLength(1),
        reason: 'the follow-up drain is left to the reconnect listener',
      );
      expect(await outbox.pendingCount, 1);
    });

    test('dispose drops the reconnection flush', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final transport = RecordingTransport();
      final connectivity = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: connectivity,
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      expect((await worker.tick()).isErr, isTrue);

      worker.dispose();
      connectivity.update(ZfaConnectivityState.wifi);
      await pumpEventQueue();

      expect(await outbox.pendingCount, 1);
      expect(transport.pushed, isEmpty);
    });

    test('an online-to-online transition does not flush', () async {
      final outbox = newOutbox(InMemoryOutboxStorage());
      final transport = RecordingTransport();
      final connectivity = ZfaConnectivityService();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(ZfaVirtualClock(1)),
        transport: transport,
        connectivity: connectivity,
      );
      addTearDown(worker.dispose);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );

      connectivity.update(ZfaConnectivityState.metered);
      await pumpEventQueue();

      expect(
        await outbox.pendingCount,
        1,
        reason: 'only a return from offline is a reconnection',
      );
      expect(transport.pushed, isEmpty);
    });
  });
}

/// A [ZfaOutboxStorage] whose next [markDelivered] throws, modelling a process
/// dying between the push and the retire.
final class RetireCrashesOnce implements ZfaOutboxStorage {
  RetireCrashesOnce(this._inner);

  final ZfaOutboxStorage _inner;
  bool crashNext = true;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) {
    if (crashNext) {
      crashNext = false;
      throw StateError('process died before the retire');
    }
    return _inner.markDelivered(entryId);
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// A [ZfaOutboxStorage] whose first cursor write fails — the defect issue
/// #909 reports: the push and the retire succeed, the cursor commit does not,
/// and the tick must still carry the pushed count instead of dropping the drain
/// as a bare `Err`.
final class FailingCursorOnce implements ZfaOutboxStorage {
  FailingCursorOnce(this._inner);

  final ZfaOutboxStorage _inner;
  bool cursorWriteFailed = false;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);
  @override
  Future<void> upsert(ZfaOutboxEntry entry) => _inner.upsert(entry);
  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) => _inner.findByKey(entityType, entityKeyWire);
  @override
  Future<List<ZfaOutboxEntry>> readPending() => _inner.readPending();
  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) =>
      _inner.readDue(nowMillis, limit: limit);
  @override
  Future<void> markDelivered(String entryId) => _inner.markDelivered(entryId);
  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) => _inner.stampAttempt(
    entryIds,
    attemptDelta: attemptDelta,
    nextRetryAtMillis: nextRetryAtMillis,
    lastError: lastError,
  );
  @override
  Future<void> compactDelivered() => _inner.compactDelivered();
  @override
  Future<String?> loadCursor() => _inner.loadCursor();
  @override
  Future<void> saveCursor(String cursor) {
    if (!cursorWriteFailed) {
      cursorWriteFailed = true;
      return Future<void>.error(StateError('cursor commit failed (simulated)'));
    }
    return _inner.saveCursor(cursor);
  }

  @override
  Future<void> clearCursor() {
    if (!cursorWriteFailed) {
      cursorWriteFailed = true;
      return Future<void>.error(StateError('cursor clear failed (simulated)'));
    }
    return _inner.clearCursor();
  }
}

/// A [ZfaOutboxStorage] whose every read fails the way a broken handle would.
final class ThrowingPendingStorage implements ZfaOutboxStorage {
  @override
  Future<void> enqueue(ZfaOutboxEntry entry) async {}

  @override
  Future<void> upsert(ZfaOutboxEntry entry) async {}

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async => throw StateError('handle closed');

  @override
  Future<List<ZfaOutboxEntry>> readPending() async =>
      throw StateError('handle closed');

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) async =>
      throw StateError('handle closed');

  @override
  Future<void> markDelivered(String entryId) async {}

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) async {}

  @override
  Future<void> compactDelivered() async {}
  @override
  Future<String?> loadCursor() async => null;
  @override
  Future<void> saveCursor(String cursor) async {}
  @override
  Future<void> clearCursor() async {}
}
