import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity` so the
/// offline sync outbox (ZFC-013) can be unit-tested without a codegen step.
final class Doc implements ZorphyEntityBase<String> {
  const Doc({required this.id, required this.title, required this.body});

  final String id;
  final String title;
  final String body;

  Doc copyWith({String? id, String? title, String? body}) => Doc(
    id: id ?? this.id,
    title: title ?? this.title,
    body: body ?? this.body,
  );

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
/// algebra a generated `<Entity>Patch` provides (the shared `ProductPatch`
/// fixture's `compose` is degenerate and returns `next`).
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

void main() {
  group('zfaMergeThreeWay', () {
    test('composes disjoint patches into one Ok patch', () {
      final result = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L'}),
        remote: const DocPatch(<String, Object?>{'body': 'R'}),
      );
      expect(result, isA<Ok<ZorphyPatch<Doc>, AppFailure>>());
      final patch = result.fold(
        (p) => p,
        (_) => const DocPatch(<String, Object?>{}),
      );
      expect(patch.toWire(), <String, Object?>{'title': 'L', 'body': 'R'});
    });

    test('flags overlapping patches as a typed conflict', () {
      final result = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L'}),
        remote: const DocPatch(<String, Object?>{'title': 'R'}),
      );
      expect(result, isA<Err<ZorphyPatch<Doc>, AppFailure>>());
      result.fold((_) {}, (failure) {
        expect(failure, isA<ConflictFailure>());
        expect(failure.code, 'sync.conflict');
        expect(failure.message, 'Three-way merge conflict on: /title');
      });
    });

    test('lists every conflicting pointer in sorted order', () {
      final result = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'L', 'body': 'L'}),
        remote: const DocPatch(<String, Object?>{'title': 'R', 'body': 'R'}),
      );
      result.fold((_) {}, (failure) {
        expect(failure.message, contains('/body, /title'));
      });
    });

    // Characterization (finding #1): a convergent same-value overlap is NOT a
    // conflict — both sides reached the same result, so the merge succeeds.
    test('resolves a convergent same-value overlap as Ok', () {
      final result = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{'title': 'X'}),
        remote: const DocPatch(<String, Object?>{'title': 'X'}),
      );
      expect(result, isA<Ok<ZorphyPatch<Doc>, AppFailure>>());
      final patch = result.fold(
        (p) => p,
        (_) => const DocPatch(<String, Object?>{}),
      );
      expect(patch.toWire(), <String, Object?>{'title': 'X'});
    });

    // Characterization (finding #2): conflict granularity is top-level only,
    // so two patches touching different sub-fields under one key still collide
    // on the parent pointer. Pins the documented limitation.
    test('reports a top-level conflict for disjoint nested edits', () {
      final result = zfaMergeThreeWay<Doc>(
        local: const DocPatch(<String, Object?>{
          'address': <String, Object?>{'city': 'A'},
        }),
        remote: const DocPatch(<String, Object?>{
          'address': <String, Object?>{'zip': 'Z'},
        }),
      );
      expect(result, isA<Err<ZorphyPatch<Doc>, AppFailure>>());
      result.fold((_) {}, (failure) {
        expect(failure, isA<ConflictFailure>());
        expect(failure.message, 'Three-way merge conflict on: /address');
      });
    });
  });

  group('ZfaSyncOutbox', () {
    test('starts empty', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      expect(outbox.isEmpty, isTrue);
      expect(outbox.pendingCount, 0);
      expect(outbox.pendingKeys, isEmpty);
    });

    test('enqueue records a key and composes a second patch for it', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));
      expect(outbox.isEmpty, isFalse);
      expect(outbox.pendingCount, 1);
      expect(outbox.pendingKeys, <String>['d1']);

      outbox.enqueue('d1', const DocPatch(<String, Object?>{'body': 'B'}));
      expect(outbox.pendingCount, 1);

      final flushed = outbox.flush(const <String, ZorphyPatch<Doc>>{});
      final merged = flushed.fold(
        (m) => m,
        (_) => <String, ZorphyPatch<Doc>>{},
      );
      expect(merged['d1']!.toWire(), <String, Object?>{
        'title': 'A',
        'body': 'B',
      });
      expect(outbox.isEmpty, isTrue);
    });

    test('flush applies a local-only key when the remote did not touch it', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));
      final flushed = outbox.flush(const <String, ZorphyPatch<Doc>>{});
      final merged = flushed.fold(
        (m) => m,
        (_) => <String, ZorphyPatch<Doc>>{},
      );
      expect(merged['d1']!.toWire(), <String, Object?>{'title': 'A'});
    });

    test('flush three-way merges a key both sides touched', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'L'}));
      final flushed = outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'body': 'R'}),
      });
      final merged = flushed.fold(
        (m) => m,
        (_) => <String, ZorphyPatch<Doc>>{},
      );
      expect(merged['d1']!.toWire(), <String, Object?>{
        'title': 'L',
        'body': 'R',
      });
      expect(outbox.isEmpty, isTrue);
    });

    test('flush aborts on the first conflict and keeps the queue', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'L'}));
      final flushed = outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'R'}),
      });
      expect(flushed, isA<Err<Map<String, ZorphyPatch<Doc>>, AppFailure>>());
      flushed.fold((_) {}, (failure) {
        expect(failure, isA<ConflictFailure>());
      });
      // The queue is intact for a later retry.
      expect(outbox.pendingCount, 1);
      expect(outbox.pendingKeys, <String>['d1']);
    });
  });

  group('ZfaConflictStrategy', () {
    final localTime = DateTime.utc(2026, 12, 1, 10);
    final remoteTime = DateTime.utc(2026, 12, 1, 11);
    const localPatch = DocPatch(<String, Object?>{'title': 'L'});
    const remotePatch = DocPatch(<String, Object?>{'title': 'R'});

    test('serverWins resolves a conflict with the remote patch', () {
      final resolved = ZfaConflictStrategy<Doc>.serverWins().resolve(
        localPatch,
        remotePatch,
      );
      expect(resolved.toWire(), <String, Object?>{'title': 'R'});
    });

    test('clientWins resolves a conflict with the local patch', () {
      final resolved = ZfaConflictStrategy<Doc>.clientWins().resolve(
        localPatch,
        remotePatch,
      );
      expect(resolved.toWire(), <String, Object?>{'title': 'L'});
    });

    test('lastWriteWins picks the newer write', () {
      final remoteNewer = ZfaConflictStrategy<Doc>.lastWriteWins(
        localAt: localTime,
        remoteAt: remoteTime,
      ).resolve(localPatch, remotePatch);
      expect(remoteNewer.toWire(), <String, Object?>{'title': 'R'});

      final localNewer = ZfaConflictStrategy<Doc>.lastWriteWins(
        localAt: remoteTime,
        remoteAt: localTime,
      ).resolve(localPatch, remotePatch);
      expect(localNewer.toWire(), <String, Object?>{'title': 'L'});
    });

    test('lastWriteWins breaks a tie with the remote write', () {
      final tie = ZfaConflictStrategy<Doc>.lastWriteWins(
        localAt: localTime,
        remoteAt: localTime,
      ).resolve(localPatch, remotePatch);
      expect(tie.toWire(), <String, Object?>{'title': 'R'});
    });

    test('customMerge delegates to the caller merge function', () {
      final merged = ZfaConflictStrategy<Doc>.customMerge(
        (local, remote) => remote.compose(local),
      ).resolve(localPatch, remotePatch);
      expect(merged.toWire(), <String, Object?>{'title': 'L'});
    });

    test(
      'flush resolves a conflict through the strategy instead of aborting',
      () {
        final outbox = ZfaSyncOutbox<Doc, String>();
        outbox.enqueue('d1', localPatch);
        final result = outbox.flush(<String, ZorphyPatch<Doc>>{
          'd1': remotePatch,
        }, strategy: ZfaConflictStrategy<Doc>.serverWins());
        final merged = result.fold(
          (value) => value,
          (_) => <String, ZorphyPatch<Doc>>{},
        );
        expect(merged['d1']?.toWire(), <String, Object?>{'title': 'R'});
        expect(outbox.isEmpty, isTrue, reason: 'the flush clears the queue');
      },
    );

    test('flush with a strategy still composes disjoint edits', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'L'}));
      final result = outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'body': 'R'}),
      }, strategy: ZfaConflictStrategy<Doc>.serverWins());
      final merged = result.fold(
        (value) => value,
        (_) => <String, ZorphyPatch<Doc>>{},
      );
      expect(merged['d1']?.toWire(), <String, Object?>{
        'title': 'L',
        'body': 'R',
      });
    });
  });

  group('compactPendingPatches', () {
    test('prunes queued patches that carry no change, in place', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'T'}));
      outbox.enqueue('d2', const DocPatch(<String, Object?>{}));
      expect(outbox.pendingCount, 2);

      final compacted = outbox.compactPendingPatches();
      expect(compacted.keys, <String>['d1']);
      expect(outbox.pendingCount, 1, reason: 'the queue itself is pruned');
      expect(outbox.pendingKeys, <String>['d1']);
    });

    test('returns an unmodifiable view of the compacted queue', () {
      final outbox = ZfaSyncOutbox<Doc, String>();
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'T'}));
      final compacted = outbox.compactPendingPatches();
      expect(
        () => compacted['d2'] = const DocPatch(<String, Object?>{}),
        throwsUnsupportedError,
      );
    });

    test('an empty outbox compacts to an empty map', () {
      final compacted = ZfaSyncOutbox<Doc, String>().compactPendingPatches();
      expect(compacted, isEmpty);
    });
  });
}
