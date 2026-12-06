import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../durable/idempotency/zfa_idempotency_store.dart';
import '../durable/sync/zfa_sync_outbox.dart';
import '../durable/wal/zfa_wal_journal.dart';

/// Registers a group of conformance tests named [description].
typedef ZfaConformanceGroupFn =
    void Function(String description, void Function() body);

/// Registers one conformance test named [description].
typedef ZfaConformanceTestFn =
    void Function(String description, FutureOr<void> Function() body);

/// Asserts that [actual] deep-equals [expected].
typedef ZfaConformanceExpectEqualFn =
    void Function(Object? actual, Object? expected, {String? reason});

/// Fails the running test with [message].
typedef ZfaConformanceFailFn = Never Function(String message);

/// A test-runner adapter so `package:zuraffa_core/testing.dart` never depends
/// on `package:test` (AGENTS.md rule 1): the caller hands in its own test
/// registration and assertion callbacks, and the shared suites drive them.
///
/// The suites only ever call the members of this class — never a global
/// `expect` — so the same contract runs unchanged under `package:test`, a
/// custom runner, or an integration harness in a downstream package.
@immutable
final class ZfaConformanceHarness {
  /// Creates a harness delegating to [group], [test], [expectEqual] and [fail].
  const ZfaConformanceHarness({
    required this.group,
    required this.test,
    required this.expectEqual,
    required this.fail,
  });

  /// Registers a test group.
  final ZfaConformanceGroupFn group;

  /// Registers a single test.
  final ZfaConformanceTestFn test;

  /// Deep-equality assertion: fails with [reason] when the values differ.
  final ZfaConformanceExpectEqualFn expectEqual;

  /// Unconditional failure.
  final ZfaConformanceFailFn fail;

  /// Asserts [actual] is `null`.
  void expectNull(Object? actual, {String? reason}) {
    expectEqual(actual, null, reason: reason);
  }

  /// Asserts [actual] is not `null`, failing with [reason] when it is.
  ///
  /// The recorded assertion is the non-null test on the ORIGINAL argument, so
  /// it is `false` exactly when this method fails: a trace pin can tell two
  /// `expectNotNull` calls apart only by their order, but a removed call
  /// shortens the trace and a null argument flips the recorded value.
  void expectNotNull(Object? actual, {String? reason}) {
    final isNotNull = actual != null;
    if (!isNotNull) {
      fail(reason ?? 'Expected a non-null value, but received null.');
    }
    expectEqual(isNotNull, true, reason: reason);
  }

  /// Asserts [actual] is `true`.
  void expectTrue(bool actual, {String? reason}) {
    expectEqual(actual, true, reason: reason);
  }

  /// Asserts [actual] is `false`.
  void expectFalse(bool actual, {String? reason}) {
    expectEqual(actual, false, reason: reason);
  }

  /// Asserts [actual] has no elements.
  void expectEmpty(Iterable<Object?> actual, {String? reason}) {
    expectEqual(actual.toList(), const <Object?>[], reason: reason);
  }

  /// Asserts [actual] holds exactly [expectedLength] elements.
  void expectHasLength(
    Iterable<Object?> actual,
    int expectedLength, {
    String? reason,
  }) {
    expectEqual(actual.length, expectedLength, reason: reason);
  }
}

/// Builds the entry the idempotency suite writes, so every field a read
/// returns is a value the test chose.
///
/// An entry defaults to a live, replay-safe in-flight lease held by
/// `worker-1`. A [ZfaIdempotencyState.committed] entry carries no lease and
/// no owner unless the test names them — that is the shape the store writes
/// on commit, so the suite reproduces it rather than a lease-carrying oddity.
ZfaIdempotencyEntry _idempotencyEntry(
  String key, {
  ZfaIdempotencyState state = ZfaIdempotencyState.inFlight,
  bool replaySafe = true,
  String? owner,
  DateTime? leaseExpiresAt,
  Map<String, Object?>? envelope,
}) {
  final committed = state == ZfaIdempotencyState.committed;
  return ZfaIdempotencyEntry(
    key: key,
    state: state,
    replaySafe: replaySafe,
    owner: owner ?? (committed ? null : 'worker-1'),
    leaseExpiresAt:
        leaseExpiresAt ?? (committed ? null : DateTime.utc(2026, 1, 1, 12)),
    envelope: envelope,
  );
}

/// Shared contract conformance suite for any [ZfaIdempotencyStorage]
/// implementation (`InMemoryZfaIdempotencyStorage` and every durable adapter).
///
/// [openHandle] returns a handle over a fresh backing store. When [reopenHandle]
/// is provided the suite also proves the entries survive closing the handle and
/// opening another over the same backing store.
void runIdempotencyStorageConformanceSuite<S>({
  required ZfaConformanceHarness harness,
  required ZfaIdempotencyStorage Function() openHandle,
  Future<S> Function()? createBackingStore,
  ZfaIdempotencyStorage Function(S backingStore)? reopenHandle,
}) {
  harness.group('ZfaIdempotencyStorage conformance suite', () {
    harness.test('reads null for an unknown key and lists no keys', () {
      final storage = openHandle();
      harness.expectNull(storage.read('req-missing'));
      harness.expectEmpty(storage.keys());
    });

    harness.test('a written entry reads back with every field intact', () {
      final storage = openHandle();
      storage.write(
        _idempotencyEntry(
          'req-1',
          leaseExpiresAt: DateTime.utc(2026, 1, 2, 12),
        ),
      );
      final loaded = storage.read('req-1');
      harness.expectNotNull(loaded);
      harness.expectEqual(loaded!.key, 'req-1');
      harness.expectEqual(loaded.state, ZfaIdempotencyState.inFlight);
      harness.expectTrue(loaded.replaySafe);
      harness.expectEqual(loaded.owner, 'worker-1');
      harness.expectEqual(loaded.leaseExpiresAt, DateTime.utc(2026, 1, 2, 12));
      harness.expectEqual(loaded.envelope, null);
    });

    harness.test('write replaces an entry in place under the same key', () {
      final storage = openHandle();
      storage.write(_idempotencyEntry('req-1'));
      storage.write(
        _idempotencyEntry(
          'req-1',
          state: ZfaIdempotencyState.committed,
          owner: null,
          leaseExpiresAt: null,
          envelope: <String, Object?>{'ok': true},
        ),
      );
      final loaded = storage.read('req-1');
      harness.expectNotNull(loaded);
      harness.expectEqual(loaded!.state, ZfaIdempotencyState.committed);
      harness.expectEqual(loaded.owner, null);
      harness.expectEqual(loaded.leaseExpiresAt, null);
      harness.expectEqual(loaded.envelope, <String, Object?>{'ok': true});
      harness.expectEqual(storage.keys().toList(), <String>['req-1']);
    });

    harness.test(
      'remove deletes a present key and is a no-op for an absent one',
      () {
        final storage = openHandle();
        storage.write(_idempotencyEntry('req-1'));
        storage.write(_idempotencyEntry('req-2'));
        harness.expectNotNull(storage.read('req-1'));
        harness.expectEqual(storage.keys().toSet(), <String>{'req-1', 'req-2'});
        storage.remove('req-1');
        harness.expectNull(storage.read('req-1'));
        harness.expectEqual(storage.keys().toSet(), <String>{'req-2'});
        storage.remove('req-never-there');
        harness.expectEqual(storage.keys().toSet(), <String>{'req-2'});
        harness.expectNotNull(storage.read('req-2'));
      },
    );

    harness.test('keys lists every key actually held', () {
      final storage = openHandle();
      for (final key in <String>['a', 'b', 'c']) {
        storage.write(_idempotencyEntry(key));
      }
      harness.expectEqual(storage.keys().toSet(), <String>{'a', 'b', 'c'});
    });

    if (createBackingStore != null && reopenHandle != null) {
      harness.test(
        'entries survive closing a handle and reopening the store',
        () async {
          final backing = await createBackingStore();
          final first = reopenHandle(backing);
          first.write(
            _idempotencyEntry(
              'req-1',
              state: ZfaIdempotencyState.committed,
              owner: null,
              leaseExpiresAt: null,
              envelope: <String, Object?>{'ok': true},
            ),
          );
          final second = reopenHandle(backing);
          final loaded = second.read('req-1');
          harness.expectNotNull(loaded);
          harness.expectEqual(loaded!.envelope, <String, Object?>{'ok': true});
          harness.expectEqual(loaded.state, ZfaIdempotencyState.committed);
          harness.expectEqual(second.keys().toList(), <String>['req-1']);
        },
      );
    }
  });
}

/// Builds a pending, replay-safe journal record for [sequence], so every
/// field a read returns is a value the suite chose.
ZfaWalRecord _journalRecord(
  int sequence, {
  ZfaWalStatus status = ZfaWalStatus.pending,
  bool replaySafe = true,
  Map<String, Object?>? wirePayload,
}) => ZfaWalRecord(
  sequence: sequence,
  intentName: 'Intent#$sequence',
  intentDigest: 'digest-$sequence',
  status: status,
  wirePayload: wirePayload,
  replaySafe: replaySafe,
);

/// Shared contract conformance suite for any [ZfaJournalStorage]
/// implementation (`InMemoryZfaJournalStorage` and every durable adapter).
///
/// [openHandle] returns a handle over a fresh backing store. When
/// [reopenHandle] is provided the suite also proves records and the sequence
/// counter survive closing the handle and opening another over the same
/// backing store.
void runJournalStorageConformanceSuite<S>({
  required ZfaConformanceHarness harness,
  required ZfaJournalStorage Function() openHandle,
  Future<S> Function()? createBackingStore,
  ZfaJournalStorage Function(S backingStore)? reopenHandle,
}) {
  harness.group('ZfaJournalStorage conformance suite', () {
    harness.test('starts empty: maxSequence is -1 and every read is empty', () {
      final storage = openHandle();
      harness.expectEqual(storage.maxSequence(), -1);
      harness.expectNull(storage.read(0));
      harness.expectEmpty(storage.readAll());
      harness.expectEmpty(storage.readPending());
    });

    harness.test(
      'append places a record at maxSequence + 1 and it reads back',
      () {
        final storage = openHandle();
        storage.append(_journalRecord(0));
        harness.expectEqual(storage.maxSequence(), 0);
        storage.append(_journalRecord(1));
        harness.expectEqual(storage.maxSequence(), 1);
        harness.expectEqual(storage.read(0), _journalRecord(0));
        harness.expectEqual(storage.read(1), _journalRecord(1));
        harness.expectEqual(storage.read(0)!.intentName, 'Intent#0');
        harness.expectEqual(storage.read(0)!.intentDigest, 'digest-0');
        harness.expectTrue(storage.read(0)!.replaySafe);
      },
    );

    harness.test('readAll returns every record in sequence order', () {
      final storage = openHandle();
      storage.append(_journalRecord(0));
      storage.append(_journalRecord(1, wirePayload: <String, Object?>{'n': 1}));
      storage.append(_journalRecord(2));
      final all = storage.readAll();
      harness.expectHasLength(all, 3);
      harness.expectEqual(all.map((r) => r.sequence).toList(), <int>[0, 1, 2]);
      harness.expectEqual(all[1].wirePayload, <String, Object?>{'n': 1});
    });

    harness.test(
      'read returns the record at a sequence and null off the end',
      () {
        final storage = openHandle();
        final record = _journalRecord(
          0,
          wirePayload: <String, Object?>{'n': 0},
        );
        storage.append(record);
        harness.expectEqual(storage.read(0), record);
        harness.expectNull(storage.read(1));
      },
    );

    harness.test(
      'write replaces the record at a sequence without reordering',
      () {
        final storage = openHandle();
        storage.append(_journalRecord(0));
        storage.append(_journalRecord(1));
        storage.append(_journalRecord(2));
        storage.write(_journalRecord(1, status: ZfaWalStatus.committed));
        final all = storage.readAll();
        harness.expectHasLength(all, 3);
        harness.expectEqual(all.map((r) => r.sequence).toList(), <int>[
          0,
          1,
          2,
        ]);
        harness.expectEqual(all[1].status, ZfaWalStatus.committed);
        harness.expectEqual(storage.read(1)!.status, ZfaWalStatus.committed);
      },
    );

    harness.test('readPending returns only the pending tail in order', () {
      final storage = openHandle();
      storage.append(_journalRecord(0, status: ZfaWalStatus.committed));
      storage.append(_journalRecord(1));
      storage.append(_journalRecord(2, status: ZfaWalStatus.committed));
      storage.append(_journalRecord(3));
      final pending = storage.readPending();
      harness.expectEqual(pending.map((r) => r.sequence).toList(), <int>[1, 3]);
    });

    harness.test(
      'write of an unknown sequence leaves the journal unchanged',
      () {
        final storage = openHandle();
        storage.append(_journalRecord(0));
        harness.expectEqual(storage.read(0)!.status, ZfaWalStatus.pending);
        storage.write(_journalRecord(9, status: ZfaWalStatus.committed));
        harness.expectEqual(storage.maxSequence(), 0);
        harness.expectEqual(storage.read(9), null);
        harness.expectEqual(
          storage.readAll().map((r) => r.status).toList(),
          <ZfaWalStatus>[ZfaWalStatus.pending],
        );
      },
    );

    if (createBackingStore != null && reopenHandle != null) {
      harness.test(
        'records and the sequence counter survive a reopen',
        () async {
          final backing = await createBackingStore();
          final first = reopenHandle(backing);
          first.append(_journalRecord(0));
          first.append(
            _journalRecord(1, wirePayload: <String, Object?>{'k': 'v'}),
          );
          final second = reopenHandle(backing);
          harness.expectEqual(second.maxSequence(), 1);
          harness.expectHasLength(second.readAll(), 2);
          harness.expectEqual(second.read(1)!.wirePayload, <String, Object?>{
            'k': 'v',
          });
          second.append(_journalRecord(2));
          harness.expectEqual(second.maxSequence(), 2);
        },
      );
    }
  });
}

/// The patch the outbox suite queues: it carries exactly the changed fields
/// and compares by its wire map, so what a backend returns is observable
/// without the suite knowing anything about the entity's real shape.
///
/// It implements the full [ZorphyPatch] contract because the storage seam
/// requires it, but the suite only ever reads a queued patch back through
/// [ZorphyPatch.toWire] and [ZorphyPatch.compose].
///
/// [compose] assumes `next` is another [ZfaConformancePatch] (it reads
/// `next.changes`); composing with a different [ZorphyPatch] implementation
/// throws a [TypeError]. This is safe in-tree — the suites only ever compose
/// two [ZfaConformancePatch] values — but the class is exported publicly via
/// `package:zuraffa_core/testing.dart`, so callers must honour the same-type
/// precondition.
final class ZfaConformancePatch<T extends ZorphyEntityBase<K>, K>
    implements ZorphyPatch<T> {
  /// Creates a patch carrying [changes].
  const ZfaConformancePatch(this.changes);

  /// The changed fields, as the wire map a backend must round-trip.
  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => changes.isNotEmpty;

  @override
  T apply(T target) => target;

  @override
  ZorphyPatch<T> compose(covariant ZorphyPatch<T> next) =>
      ZfaConformancePatch<T, K>(<String, Object?>{
        ...changes,
        ...(next as ZfaConformancePatch<T, K>).changes,
      });

  @override
  ZorphyPatch<T> invert(T before) =>
      ZfaConformancePatch<T, K>(const <String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// Shared contract conformance suite for any [ZfaOutboxStorage]
/// implementation (`InMemoryZfaOutboxStorage` and every durable adapter).
///
/// The suite is generic over the caller's entity type [T] and key type [K]:
/// [openHandle] returns a handle over a fresh backing store and [key] builds a
/// key from the small integer the suite names. When [reopenHandle] is
/// provided the suite also proves the pending queue and the tombstones survive
/// opening another handle over the same backing store.
void runOutboxStorageConformanceSuite<S, T extends ZorphyEntityBase<K>, K>({
  required ZfaConformanceHarness harness,
  required ZfaOutboxStorage<T, K> Function() openHandle,
  required K Function(int index) key,
  Future<S> Function()? createBackingStore,
  ZfaOutboxStorage<T, K> Function(S backingStore)? reopenHandle,
}) {
  harness.group('ZfaOutboxStorage conformance suite', () {
    harness.test('starts empty: no pending patch and no tombstone', () {
      final storage = openHandle();
      harness.expectEmpty(storage.readPending().keys);
      harness.expectEmpty(storage.readTombstones());
    });

    harness.test(
      'writePending stores the queue and readPending returns it',
      () {
        final storage = openHandle();
        storage.writePending(<K, ZorphyPatch<T>>{
          key(1): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'A'}),
          key(2): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'B'}),
        });
        final pending = storage.readPending();
        harness.expectEqual(pending.keys.toSet(), <K>{key(1), key(2)});
        harness.expectEqual(pending[key(1)]!.toWire(), <String, Object?>{
          'title': 'A',
        });
        harness.expectEqual(pending[key(2)]!.toWire(), <String, Object?>{
          'title': 'B',
        });
      },
    );

    harness.test(
      'writePending replaces the whole queue rather than merging',
      () {
        final storage = openHandle();
        storage.writePending(<K, ZorphyPatch<T>>{
          key(1): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'A'}),
        });
        storage.writePending(<K, ZorphyPatch<T>>{
          key(2): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'B'}),
        });
        harness.expectEqual(storage.readPending().keys.toSet(), <K>{key(2)});
      },
    );

    harness.test('a composed patch round-trips with every field intact', () {
      final storage = openHandle();
      final composed = ZfaConformancePatch<T, K>(<String, Object?>{
        'title': 'A',
      }).compose(ZfaConformancePatch<T, K>(<String, Object?>{'id': 'x'}));
      storage.writePending(<K, ZorphyPatch<T>>{key(1): composed});
      harness.expectEqual(
        storage.readPending()[key(1)]!.toWire(),
        <String, Object?>{'title': 'A', 'id': 'x'},
      );
    });

    harness.test(
      'writeTombstones stores the set and readTombstones returns it',
      () {
        final storage = openHandle();
        storage.writeTombstones(<K>{key(1), key(2)});
        harness.expectEqual(storage.readTombstones(), <K>{key(1), key(2)});
        storage.writeTombstones(<K>{});
        harness.expectEmpty(storage.readTombstones());
      },
    );

    harness.test('writing the queue leaves the tombstones untouched', () {
      final storage = openHandle();
      storage.writePending(<K, ZorphyPatch<T>>{
        key(1): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'A'}),
      });
      harness.expectEmpty(storage.readTombstones());
    });

    harness.test('writing the tombstones leaves the queue untouched', () {
      final storage = openHandle();
      storage.writePending(<K, ZorphyPatch<T>>{
        key(1): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'A'}),
      });
      storage.writeTombstones(<K>{key(9)});
      harness.expectEqual(storage.readPending().keys.toSet(), <K>{key(1)});
      harness.expectEqual(storage.readTombstones(), <K>{key(9)});
    });

    if (createBackingStore != null && reopenHandle != null) {
      harness.test('the queue and the tombstones survive a reopen', () async {
        final backing = await createBackingStore();
        final first = reopenHandle(backing);
        first.writePending(<K, ZorphyPatch<T>>{
          key(1): ZfaConformancePatch<T, K>(<String, Object?>{'title': 'A'}),
        });
        first.writeTombstones(<K>{key(7)});
        final second = reopenHandle(backing);
        harness.expectEqual(second.readPending().keys.toSet(), <K>{key(1)});
        harness.expectEqual(
          second.readPending()[key(1)]!.toWire(),
          <String, Object?>{'title': 'A'},
        );
        harness.expectEqual(second.readTombstones(), <K>{key(7)});
      });
    }
  });
}
