import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity` so the
/// offline sync outbox (ZFC-013, #79) can be unit-tested without a codegen step.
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

/// A patch over [Doc] whose `compose` merges the change maps — the real
/// algebra a generated `<Entity>Patch` provides.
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

/// The codec bridging typed keys/patches and [ZfaOutboxEntry]'s wire maps —
/// the shape a generated `<Entity>OutboxCodec` provides.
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

ZfaSyncOutbox<Doc, String> newOutbox({
  ZfaOutboxStorage? storage,
  ZfaConflictStrategy strategy = ZfaConflictStrategy.failOnConflict,
}) => ZfaSyncOutbox<Doc, String>(
  storage: storage ?? InMemoryOutboxStorage(),
  codec: const DocOutboxCodec(),
  conflictStrategy: strategy,
);

ZorphyPatch<Doc> okPatch(Result<ZorphyPatch<Doc>, AppFailure> outcome) =>
    outcome.fold((p) => p, (f) => fail('expected Ok, got $f'));

AppFailure errFailure<T>(Result<T, AppFailure> outcome) =>
    outcome.fold((_) => fail('expected Err'), (f) => f);

void main() {
  group('zfaMergeThreeWay', () {
    test('composes disjoint edits', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'A'}),
        remote: const DocPatch(<String, Object?>{'body': 'B'}),
      );
      expect(okPatch(merged).toWire(), <String, Object?>{
        'title': 'A',
        'body': 'B',
      });
    });

    test('keeps the shared value for convergent edits', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'same'}),
        remote: const DocPatch(<String, Object?>{'title': 'same'}),
      );
      expect(okPatch(merged).toWire(), <String, Object?>{'title': 'same'});
    });

    test('reports divergent edits as a typed conflict', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L'}),
        remote: const DocPatch(<String, Object?>{'title': 'R'}),
      );
      final failure = errFailure(merged);
      expect(failure, isA<ConflictFailure>());
      expect(failure.code, 'sync.conflict');
      expect(failure.message, contains('/title'));
    });

    test('composes non-overlapping edits under every strategy', () {
      for (final strategy in ZfaConflictStrategy.values) {
        final merged = zfaMergeThreeWay<Doc>(
          local: const DocPatch(<String, Object?>{'title': 'A'}),
          remote: const DocPatch(<String, Object?>{'body': 'B'}),
          strategy: strategy,
        );
        expect(okPatch(merged).toWire(), <String, Object?>{
          'title': 'A',
          'body': 'B',
        }, reason: '$strategy must compose disjoint edits');
      }
    });

    test('localWins applies remote then local', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L', 'body': 'x'}),
        remote: const DocPatch(<String, Object?>{'title': 'R', 'note': 'y'}),
        strategy: ZfaConflictStrategy.localWins,
      );
      expect(okPatch(merged).toWire(), <String, Object?>{
        'title': 'L',
        'body': 'x',
        'note': 'y',
      });
    });

    test('remoteWins applies local then remote', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L', 'body': 'x'}),
        remote: const DocPatch(<String, Object?>{'title': 'R', 'note': 'y'}),
        strategy: ZfaConflictStrategy.remoteWins,
      );
      expect(okPatch(merged).toWire(), <String, Object?>{
        'title': 'R',
        'body': 'x',
        'note': 'y',
      });
    });

    test('failOnConflict returns ConflictFailure for divergent edits', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L'}),
        remote: const DocPatch(<String, Object?>{'title': 'R'}),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });
  });

  group('ZfaSyncOutbox', () {
    test('starts empty', () async {
      final outbox = newOutbox();
      expect(await outbox.isEmpty, isTrue);
      expect(await outbox.pendingCount, 0);
    });

    test('enqueues and flushes a local-only key', () async {
      final outbox = newOutbox();
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );
      expect(await outbox.pendingCount, 1);
      expect(await outbox.pendingKeys, <String>['d1']);

      final flushed = await outbox.flush(const <String, ZorphyPatch<Doc>>{});
      final merged = flushed.fold(
        (m) => m,
        (f) => fail('expected flush Ok, got $f'),
      );
      expect(merged['d1']!.toWire(), <String, Object?>{'title': 'A'});
      expect(await outbox.isEmpty, isTrue);
    });

    test(
      'persists the entity type discriminator (T name), not a constant',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage: storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        // The queued entry carries Doc's runtime type name, so entries for
        // different entity types are discriminable (not all 'ZorphyEntity').
        expect((await storage.readPending()).single.entityType, 'Doc');
      },
    );

    test(
      'an injected entityTypeName resolver overrides the discriminator',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = ZfaSyncOutbox<Doc, String>(
          storage: storage,
          codec: const DocOutboxCodec(),
          entityTypeName: (_) => 'custom.Doc',
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        expect((await storage.readPending()).single.entityType, 'custom.Doc');
      },
    );

    test(
      'coalesces repeated edits to one key into one cumulative entry',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage: storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'body': 'B'}),
          requestId: 'req-2',
        );
        expect(await outbox.pendingCount, 1);
        expect(await outbox.pendingKeys, <String>['d1']);
        final pending = await storage.readPending();
        expect(pending.single.patchWire, <String, Object?>{
          'title': 'A',
          'body': 'B',
        });
      },
    );

    test(
      'flush three-way merges a key both sides touched with disjoint edits',
      () async {
        final outbox = newOutbox();
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'req-1',
        );
        final flushed = await outbox.flush(<String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'body': 'R'}),
        });
        final merged = flushed.fold(
          (m) => m,
          (f) => fail('expected flush Ok, got $f'),
        );
        expect(merged['d1']!.toWire(), <String, Object?>{
          'title': 'L',
          'body': 'R',
        });
        expect(await outbox.isEmpty, isTrue);
      },
    );

    test(
      'failOnConflict aborts on the first conflict and keeps the queue',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage: storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'req-1',
        );
        final flushed = await outbox.flush(<String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'title': 'R'}),
        });
        final failure = errFailure(flushed);
        expect(failure, isA<ConflictFailure>());
        expect(failure.code, 'sync.conflict');
        expect(
          failure.message,
          'Three-way merge conflict on: /title',
          reason: 'the message names the diverging paths',
        );
        // The queue is intact for a later retry.
        expect(await outbox.pendingCount, 1);
        expect(await outbox.pendingKeys, <String>['d1']);
      },
    );

    test('localWins resolves a divergent key with the local value', () async {
      final outbox = newOutbox(strategy: ZfaConflictStrategy.localWins);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'req-1',
      );
      final flushed = await outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'R', 'note': 'y'}),
      });
      final merged = flushed.fold(
        (m) => m,
        (f) => fail('expected flush Ok, got $f'),
      );
      expect(merged['d1']!.toWire(), <String, Object?>{
        'title': 'L',
        'note': 'y',
      });
    });

    test('remoteWins resolves a divergent key with the remote value', () async {
      final outbox = newOutbox(strategy: ZfaConflictStrategy.remoteWins);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'req-1',
      );
      final flushed = await outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'R', 'note': 'y'}),
      });
      final merged = flushed.fold(
        (m) => m,
        (f) => fail('expected flush Ok, got $f'),
      );
      expect(merged['d1']!.toWire(), <String, Object?>{
        'title': 'R',
        'note': 'y',
      });
    });

    test(
      'pending entries survive a new outbox over the same storage',
      () async {
        final storage = InMemoryOutboxStorage();
        final first = newOutbox(storage: storage);
        await first.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        final reopened = newOutbox(storage: storage);
        expect(await reopened.pendingCount, 1);
        expect(await reopened.pendingKeys, <String>['d1']);
      },
    );

    test(
      'a BoundaryErr from decodeKey surfaces as BoundaryViolationFailure',
      () async {
        final storage = InMemoryOutboxStorage();
        await storage.enqueue(
          ZfaOutboxEntry.fromTrusted(
            entryId: 'bad-key',
            entityType: 'Doc',
            entityKeyWire: const <String, Object?>{'id': 42},
            requestId: 'req-9',
            patchWire: const <String, Object?>{'title': 'x'},
            createdAtMillis: 1,
            attemptCount: 0,
          ),
        );
        final outbox = newOutbox(storage: storage);
        final flushed = await outbox.flush(const <String, ZorphyPatch<Doc>>{});
        final failure = errFailure(flushed);
        expect(failure, isA<BoundaryViolationFailure>());
        final violation = failure as BoundaryViolationFailure;
        expect(violation.violations.single.path, '/id');
        // Nothing was marked delivered: the entry stays pending.
        expect((await storage.readPending()).single.entryId, 'bad-key');
      },
    );

    test('a BoundaryErr from decodePatch surfaces as BoundaryViolationFailure '
        'and keeps the queue intact', () async {
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'bad-patch',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd1'},
          requestId: 'req-10',
          patchWire: const <String, Object?>{'title': 'x'},
          createdAtMillis: 1,
          attemptCount: 0,
        ),
      );
      final outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const BadPatchCodec(),
      );
      final flushed = await outbox.flush(const <String, ZorphyPatch<Doc>>{});
      final failure = errFailure(flushed);
      expect(failure, isA<BoundaryViolationFailure>());
      final violation = failure as BoundaryViolationFailure;
      expect(violation.code, 'outbox_patch_decode_failed');
      expect(violation.isRetryable, isFalse);
      expect(violation.message, contains('bad-patch'));
      expect(violation.violations.single.path, '/patch');
      // Atomic: a failing patch decode marks nothing delivered.
      expect((await storage.readPending()).single.entryId, 'bad-patch');
    });

    test('the storage enqueue is an in-place upsert at every index, not only '
        'at the head', () async {
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'head',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd0'},
          requestId: 'req-0',
          patchWire: const <String, Object?>{'title': 'A'},
          createdAtMillis: 1,
          attemptCount: 0,
        ),
      );
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'tail',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd1'},
          requestId: 'req-1',
          patchWire: const <String, Object?>{'title': 'B'},
          createdAtMillis: 2,
          attemptCount: 0,
        ),
      );
      // Same entryId as the SECOND entry: an upsert must replace it in place,
      // not append a duplicate.
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'tail',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd1'},
          requestId: 'req-2',
          patchWire: const <String, Object?>{'title': 'C'},
          createdAtMillis: 2,
          attemptCount: 0,
        ),
      );
      final pending = await storage.readPending();
      expect(pending.map((e) => e.entryId), <String>['head', 'tail']);
      expect(pending.last.patchWire, <String, Object?>{'title': 'C'});
      expect(pending.last.requestId, 'req-2');
    });

    test(
      'a stored key wire that only matches in LENGTH is not the same key',
      () async {
        final storage = InMemoryOutboxStorage();
        await storage.enqueue(
          ZfaOutboxEntry.fromTrusted(
            entryId: 'seeded',
            entityType: 'Doc',
            entityKeyWire: const <String, Object?>{'zzz': null},
            requestId: 'req-old',
            patchWire: const <String, Object?>{'title': 'queued'},
            createdAtMillis: 1,
            attemptCount: 0,
          ),
        );
        final outbox = newOutbox(storage: storage);
        // `{'id': 'd1'}` and `{'zzz': null}` have the same length and no key in
        // common, so they are different keys: the fresh entry must be appended.
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'body': 'B'}),
          requestId: 'req-new',
        );
        final pending = await storage.readPending();
        expect(pending, hasLength(2));
        expect(pending.map((e) => e.entryId), contains('seeded'));
        expect(pending.map((e) => e.requestId), contains('req-old'));
        expect(await outbox.pendingKeys, <String>['d1']);
      },
    );

    test('enqueue overwrites a corrupt same-key entry in place instead of '
        'leaving it to block every flush', () async {
      final storage = InMemoryOutboxStorage();
      await storage.enqueue(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'corrupt-entry',
          entityType: 'Doc',
          entityKeyWire: const <String, Object?>{'id': 'd1'},
          requestId: 'req-old',
          patchWire: const <String, Object?>{'title': 'corrupt'},
          createdAtMillis: 1,
          attemptCount: 0,
        ),
      );
      final outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const BadPatchCodec(),
      );

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'fresh'}),
        requestId: 'req-new',
      );

      // The corrupt entry was replaced in place (same entryId), not joined by
      // a second entry — so the queue holds one entry, not two.
      final pending = await storage.readPending();
      expect(pending, hasLength(1));
      expect(pending.single.entryId, 'corrupt-entry');
      expect(pending.single.patchWire, <String, Object?>{'body': 'fresh'});
      expect(pending.single.requestId, 'req-new');
    });

    test(
      'two queued entries for one key compose into a single merged patch',
      () async {
        final storage = InMemoryOutboxStorage();
        await storage.enqueue(
          ZfaOutboxEntry.fromTrusted(
            entryId: 'k-1',
            entityType: 'Doc',
            entityKeyWire: const <String, Object?>{'id': 'd1'},
            requestId: 'req-a',
            patchWire: const <String, Object?>{'title': 'first'},
            createdAtMillis: 1,
            attemptCount: 0,
          ),
        );
        await storage.enqueue(
          ZfaOutboxEntry.fromTrusted(
            entryId: 'k-2',
            entityType: 'Doc',
            entityKeyWire: const <String, Object?>{'id': 'd1'},
            requestId: 'req-b',
            patchWire: const <String, Object?>{'body': 'second'},
            createdAtMillis: 2,
            attemptCount: 0,
          ),
        );
        final outbox = newOutbox(storage: storage);
        final merged = (await outbox.flush(const <String, ZorphyPatch<Doc>>{}))
            .fold((m) => m, (f) => fail('expected Ok, got $f'));
        // One key, carrying both changes (the second composed onto the first).
        expect(merged.keys, <String>['d1']);
        final patch = merged['d1']! as DocPatch;
        expect(patch.changes, <String, Object?>{
          'title': 'first',
          'body': 'second',
        });
        // Both entries retire together.
        expect(await storage.readPending(), isEmpty);
      },
    );

    test('ZfaDecodedOutboxMutation carries key, patch and replaced ids', () {
      const patch = DocPatch(<String, Object?>{'title': 't'});
      const mutation = ZfaDecodedOutboxMutation(
        key: 'd1',
        patch: patch,
        replacesEntryIds: <String>['k-1', 'k-2'],
      );
      expect(mutation.key, 'd1');
      expect(mutation.patch, same(patch));
      expect(mutation.replacesEntryIds, <String>['k-1', 'k-2']);
    });
  });
}

/// A codec whose [decodePatch] always fails at the boundary, so the outbox's
/// patch-decode error path can be exercised.
final class BadPatchCodec implements ZfaOutboxCodec<Doc, String> {
  const BadPatchCodec();

  @override
  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> wire) =>
      BoundaryOk<String>(wire['id']! as String);

  @override
  ZorphyBoundaryResult<ZorphyPatch<Doc>> decodePatch(
    Map<String, Object?> wire,
  ) => BoundaryErr<ZorphyPatch<Doc>>(
    targetType: 'DocPatch',
    violations: <FieldViolation>[
      FieldViolation(path: '/patch', expected: 'Map', actual: 'corrupt'),
    ],
  );

  @override
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Doc> patch) => patch.toWire();
}
