import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity` so the
/// offline sync outbox (ZFC-013, #79) can be unit-tested without a codegen step.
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

/// A patch over [Doc] with an explicit changed-path set and wire map, so a
/// merge test can name a NESTED pointer (`/items/0`) the flat [Doc] fields
/// cannot express, and carry a `List`/`Map` value at it.
final class NestedPatch implements ZorphyPatch<Doc> {
  const NestedPatch({required this.paths, required this.wire});

  final Set<String> paths;
  final Map<String, Object?> wire;

  @override
  bool get isEmpty => wire.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => paths;

  @override
  Doc apply(Doc target) => target;

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) => next;

  @override
  ZorphyPatch<Doc> invert(Doc before) => const DocPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => wire;
}

/// A test patch whose wire carries collection deltas under field keys and
/// whose compose merges two wires with the right operand winning a leaf — the
/// side-selection [ZfaConflictStrategy] makes, so a test can assert that
/// `localWins`/`remoteWins` carried the winning side's delta for a conflicted
/// path. A plain [NestedPatch] cannot show that: its compose returns the
/// operand, which would make the assertion true for either side.
class DeltaWirePatch implements ZorphyPatch<Doc> {
  const DeltaWirePatch({required this.paths, required this.wire});

  final Set<String> paths;
  final Map<String, Object?> wire;

  @override
  bool get isEmpty => wire.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => paths;

  @override
  Doc apply(Doc target) => target;

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) {
    final other = next as DeltaWirePatch;
    return DeltaWirePatch(paths: paths, wire: _mergeWire(wire, other.wire));
  }

  @override
  ZorphyPatch<Doc> invert(Doc before) => const DocPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => wire;
}

/// Merges [a] and [b] with [b] winning a leaf: maps recurse, lists and scalars
/// take [b]. Enough to show which side the strategy composed for a conflicted
/// path without reimplementing the delta algebra — a broken strategy that
/// swapped the operands would surface the loser's wire here.
Map<String, Object?> _mergeWire(
  Map<String, Object?> a,
  Map<String, Object?> b,
) {
  final merged = <String, Object?>{...a};
  for (final entry in b.entries) {
    final existing = merged[entry.key];
    final next = entry.value;
    merged[entry.key] =
        (existing is Map<String, Object?> && next is Map<String, Object?>)
        ? _mergeWire(existing, next)
        : next;
  }
  return merged;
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

/// A second test-only entity type, so two outboxes of DIFFERENT entity types
/// can share one [ZfaOutboxStorage] and prove they cannot observe or mutate
/// each other's entries.
final class Memo
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const Memo({required this.id, required this.text});

  final String id;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is Memo && other.id == id && other.text == text;

  @override
  int get hashCode => Object.hash(id, text);

  @override
  String toString() => 'Memo($id, $text)';
}

/// The [Memo] counterpart of [DocPatch].
final class MemoPatch implements ZorphyPatch<Memo> {
  const MemoPatch(this.changes);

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
  Memo apply(Memo target) => Memo(
    id: changes['id'] as String? ?? target.id,
    text: changes['text'] as String? ?? target.text,
  );

  @override
  ZorphyPatch<Memo> compose(covariant ZorphyPatch<Memo> next) {
    final other = next as MemoPatch;
    return MemoPatch(<String, Object?>{...changes, ...other.changes});
  }

  @override
  ZorphyPatch<Memo> invert(Memo before) => const MemoPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// The [Memo] counterpart of [DocOutboxCodec].
final class MemoOutboxCodec implements ZfaOutboxCodec<Memo, String> {
  const MemoOutboxCodec();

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
  ZorphyBoundaryResult<ZorphyPatch<Memo>> decodePatch(
    Map<String, Object?> wire,
  ) =>
      BoundaryOk<ZorphyPatch<Memo>>(MemoPatch(Map<String, Object?>.from(wire)));

  @override
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Memo> patch) => patch.toWire();
}

ZfaSyncOutbox<Doc, String> newOutbox({
  ZfaOutboxStorage? storage,
  ZfaConflictStrategy strategy = ZfaConflictStrategy.failOnConflict,
}) => ZfaSyncOutbox<Doc, String>(
  storage: storage ?? InMemoryOutboxStorage(),
  codec: const DocOutboxCodec(),
  conflictStrategy: strategy,
);

ZfaSyncOutbox<Memo, String> newMemoOutbox({ZfaOutboxStorage? storage}) =>
    ZfaSyncOutbox<Memo, String>(
      storage: storage ?? InMemoryOutboxStorage(),
      codec: const MemoOutboxCodec(),
    );

ZorphyPatch<Doc> okPatch(Result<ZorphyPatch<Doc>, AppFailure> outcome) =>
    outcome.fold((p) => p, (f) => fail('expected Ok, got $f'));

AppFailure errFailure<T>(Result<T, AppFailure> outcome) =>
    outcome.fold((_) => fail('expected Err'), (f) => f);

/// A context whose cancellation token is already cancelled, so every
/// cooperative checkpoint refuses.
ZfaContext cancelledContext() {
  final token = CancellationToken();
  token.cancel('cancelled by the test');
  return ZfaContext.root(cancellation: token);
}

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
      expect(failure.message, 'Three-way merge conflict on: /title');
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

    test('the failure type is ConflictFailure by signature, so resolve cannot '
        'misclassify a non-conflict error as a conflict', () {
      // #247: the Err branch in ZfaSyncOutbox.resolve reports its failure as a
      // conflict. That stays sound only while this signature is
      // ConflictFailure: widening it to AppFailure makes resolve's switch
      // non-exhaustive, and this declared type stops compiling, forcing the
      // type guard to be added together with the new error path.
      final Result<ZorphyPatch<Doc>, ConflictFailure> merged =
          zfaMergeThreeWay<Doc>(
            local: const DocPatch(<String, Object?>{'title': 'L'}),
            remote: const DocPatch(<String, Object?>{'title': 'R'}),
          );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test(
      'resolves a list pointer by index, so divergent list edits conflict',
      () {
        // `/items/0` is a nested location: read as a top-level key it would
        // compare null with null and silently declare the edits convergent.
        final merged = zfaMergeThreeWay<Doc>(
          local: const NestedPatch(
            paths: <String>{'/items/0'},
            wire: <String, Object?>{
              'items': <Object?>['a', 'b'],
            },
          ),
          remote: const NestedPatch(
            paths: <String>{'/items/0'},
            wire: <String, Object?>{
              'items': <Object?>['c', 'b'],
            },
          ),
        );
        expect(errFailure(merged).message, contains('/items/0'));
      },
    );

    test('divergent MapPatchDelta puts on a shared key conflict', () {
      // MapPatchDelta as a bare op list (`[{'op':'put','key':...}]`): resolving
      // the keyed pointer through the ops must see 'L' against 'R'. Resolving
      // it as a plain map/list found null on both sides and silently converged.
      final local = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'L'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'R'),
          ]).toWireSteps(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/meta/k'),
      );
    });

    test('a pointer the ops container does not carry fails closed (unresolvable)', () {
      // The remote side carries '/meta/missing' only as an ops container that
      // has no op for 'missing', so resolving the token through the ops yields
      // the _unresolvable sentinel (zfa_sync_drain.dart:169) while the local
      // side reads it as a plain value — the two must diverge (fail closed)
      // instead of converging on a null read.
      final local = DeltaWirePatch(
        paths: <String>{'/meta/missing'},
        wire: <String, Object?>{
          'meta': <String, Object?>{'missing': 'L'},
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/missing'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'R'),
          ]).toWireSteps(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/meta/missing'),
      );
    });

    test('resolving a path through an ops container with a non-matching token '
        'is unresolvable', () {
      // The patch path /meta/zzz traverses the ops container at /meta, but
      // 'zzz' matches neither an op key ('k') nor a positional index, so the
      // pointer cannot be resolved and the merge reports it unresolvable
      // instead of silently converging (the _resolveToken ops-miss branch).
      final local = DeltaWirePatch(
        paths: <String>{'/meta/zzz'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'L'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/zzz'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'R'),
          ]).toWireSteps(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
        isNotNull,
        reason:
            'an ops-container token that matches no key/index is '
            'unresolvable, not a silent convergence',
      );
    });
    test(
      'divergent MapPatchDelta map-wrapper form on a shared key conflicts',
      () {
        // 3.11.8's MapPatchDelta.toWire is the `{'ops': [...]}` wrapper; the
        // resolver must read that spelling too, not only the bare step list.
        final local = DeltaWirePatch(
          paths: <String>{'/meta/k'},
          wire: <String, Object?>{
            'meta': MapPatchDelta<String, Object?>([
              MapPatchOp<String, Object?>.put('k', 'L'),
            ]).toWire(),
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/meta/k'},
          wire: <String, Object?>{
            'meta': MapPatchDelta<String, Object?>([
              MapPatchOp<String, Object?>.put('k', 'R'),
            ]).toWire(),
          },
        );
        expect(
          errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote))
              .message,
          contains('/meta/k'),
        );
      },
    );

    test('a declared path absent from its delta op container fails closed', () {
      final local = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('other', 'L'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'R'),
          ]).toWireSteps(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/meta/k'),
      );
    });

    test('convergent MapPatchDelta puts on a shared key stay convergent', () {
      final local = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'same'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'same'),
          ]).toWireSteps(),
        },
      );
      expect(
        okPatch(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
        isA<ZorphyPatch<Doc>>(),
      );
    });

    test('remove vs put on a shared key through a MapPatchDelta conflicts', () {
      // A delete resolves to a sentinel, not a value: removing 'k' the other
      // side still set must diverge, not read as null == null.
      final local = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.remove('k'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.put('k', 'R'),
          ]).toWireSteps(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/meta/k'),
      );
    });

    test('remove vs remove through a MapPatchDelta converges', () {
      final local = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.remove('k'),
          ]).toWireSteps(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/meta/k'},
        wire: <String, Object?>{
          'meta': MapPatchDelta<String, Object?>([
            MapPatchOp<String, Object?>.remove('k'),
          ]).toWireSteps(),
        },
      );
      expect(
        okPatch(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
        isA<ZorphyPatch<Doc>>(),
      );
    });

    test('divergent ListPatchDelta updateAt on a shared index conflicts', () {
      // ListPatchDelta as the `{'ops': [...]}` wrapper: a positional
      // updateAt must resolve through the op's index, not as a list index into
      // the container.
      final local = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': ListPatchDelta<String>([
            ListPatchOp<String>.updateAt(0, 'L'),
          ]).toWire(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': ListPatchDelta<String>([
            ListPatchOp<String>.updateAt(0, 'R'),
          ]).toWire(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/items/0'),
      );
    });

    test(
      'convergent ListPatchDelta updateAt on a shared index stays convergent',
      () {
        final local = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'same'),
            ]).toWire(),
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'same'),
            ]).toWire(),
          },
        );
        expect(
          okPatch(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
          isA<ZorphyPatch<Doc>>(),
        );
      },
    );

    test('divergent keyed ListPatchDelta upsert on a shared key conflicts', () {
      // A keyed upsert names its element by key (`/items/x`), surviving a
      // shift that a positional index would not; resolving it must see 'L'
      // against 'R'.
      final local = DeltaWirePatch(
        paths: <String>{'/items/x'},
        wire: <String, Object?>{
          'items': ListPatchDelta<String>([
            ListPatchOp<String>.upsert(0, 'L', key: 'x'),
          ]).toWire(),
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/items/x'},
        wire: <String, Object?>{
          'items': ListPatchDelta<String>([
            ListPatchOp<String>.upsert(0, 'R', key: 'x'),
          ]).toWire(),
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/items/x'),
      );
    });

    test(
      'divergent ListPatchDelta under localWins carries the local delta',
      () {
        final local = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'L'),
            ]).toWire(),
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'R'),
            ]).toWire(),
          },
        );
        final merged = okPatch(
          zfaMergeThreeWay<Doc>(
            local: local,
            remote: remote,
            strategy: ZfaConflictStrategy.localWins,
          ),
        );
        expect(merged.toWire()['items'], local.wire['items']);
      },
    );

    test(
      'divergent ListPatchDelta under remoteWins carries the remote delta',
      () {
        final local = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'L'),
            ]).toWire(),
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': ListPatchDelta<String>([
              ListPatchOp<String>.updateAt(0, 'R'),
            ]).toWire(),
          },
        );
        final merged = okPatch(
          zfaMergeThreeWay<Doc>(
            local: local,
            remote: remote,
            strategy: ZfaConflictStrategy.remoteWins,
          ),
        );
        expect(merged.toWire()['items'], remote.wire['items']);
      },
    );

    test('compares the resolved pointer, not the whole wire node', () {
      // Both patches name `/items/0` and set it to the same element; the wires
      // differ only outside that pointer. Resolving the pointer sees the
      // convergence, while returning the whole node would call it a conflict.
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>['a', 'b'],
            'note': 'local',
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>['a', 'b'],
            'note': 'remote',
          },
        ),
      );
      expect(okPatch(merged), isA<ZorphyPatch<Doc>>());
    });

    test('unescapes a ~1 pointer token to / before resolving it', () {
      // RFC 6901: `/a~1b` names the key `a/b`. The two wires carry different
      // values under that key, so the pointer is divergent; a resolver that
      // leaves `~1` unescaped looks up `a~1b`, finds null on both sides and
      // silently calls the edits convergent.
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/a~1b'},
          wire: <String, Object?>{'a/b': 1},
        ),
        remote: const NestedPatch(
          paths: <String>{'/a~1b'},
          wire: <String, Object?>{'a/b': 2},
        ),
      );
      expect(errFailure(merged).message, contains('/a~1b'));
    });

    test(
      'a pointer into an op container missing the token resolves unresolvable',
      () {
        // Resolution reads a delta op container as ops; a pointer naming a
        // token the container does not carry is [_unresolvable] and fails
        // closed rather than silently converging.
        final merged = zfaMergeThreeWay<Doc>(
          local: const NestedPatch(
            paths: <String>{'/items/0/b'},
            wire: <String, Object?>{
              'items': <Object?>[
                <String, Object?>{
                  'ops': <Object?>[
                    <String, Object?>{'op': 'put', 'key': 'a', 'value': 1},
                  ],
                },
              ],
            },
          ),
          remote: const NestedPatch(
            paths: <String>{'/items/0/b'},
            wire: <String, Object?>{
              'items': <Object?>[
                <String, Object?>{
                  'ops': <Object?>[
                    <String, Object?>{'op': 'put', 'key': 'a', 'value': 2},
                  ],
                },
              ],
            },
          ),
        );
        expect(errFailure(merged), isNotNull);
      },
    );

    test(
      'an index equal to the list length reads as null, not out of bounds',
      () {
        // The boundary is `index >= length`: index 2 in a two-element list has
        // no element, so both sides resolve to null and the edits converge.
        final merged = zfaMergeThreeWay<Doc>(
          local: const NestedPatch(
            paths: <String>{'/items/2'},
            wire: <String, Object?>{
              'items': <Object?>['a', 'b'],
            },
          ),
          remote: const NestedPatch(
            paths: <String>{'/items/2'},
            wire: <String, Object?>{
              'items': <Object?>['a', 'b'],
            },
          ),
        );
        expect(okPatch(merged), isA<ZorphyPatch<Doc>>());
      },
    );

    test('nested maps compare by content: a differing length conflicts', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1},
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1, 'b': 2},
          },
        ),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test('nested maps compare by content: a missing key conflicts', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1},
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'b': 1},
          },
        ),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test('nested maps compare by content: a differing value conflicts', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1},
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 2},
          },
        ),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test('separately built equal maps converge', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1},
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/meta'},
          wire: <String, Object?>{
            'meta': <String, Object?>{'a': 1},
          },
        ),
      );
      expect(okPatch(merged), isA<ZorphyPatch<Doc>>());
    });

    test('nested lists compare by content: a differing length conflicts', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1],
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1, 2],
          },
        ),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test('nested lists compare by content: a differing element conflicts', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1, 2],
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1, 3],
          },
        ),
      );
      expect(errFailure(merged), isA<ConflictFailure>());
    });

    test('separately built equal lists converge', () {
      final merged = zfaMergeThreeWay<Doc>(
        local: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1, 2],
          },
        ),
        remote: const NestedPatch(
          paths: <String>{'/items'},
          wire: <String, Object?>{
            'items': <Object?>[1, 2],
          },
        ),
      );
      expect(okPatch(merged), isA<ZorphyPatch<Doc>>());
    });

    test('divergent ListPatchDelta append on a shared position conflicts', () {
      // An append op carries its target position so the resolver addresses it
      // and reads its payload through _opValue's append arm (lines 240-241);
      // two sides appending different elements to that position must conflict,
      // not read as null == null.
      final local = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': <Object?>[
            <String, Object?>{'op': 'append', 'item': 'L', 'index': 0},
          ],
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': <Object?>[
            <String, Object?>{'op': 'append', 'item': 'R', 'index': 0},
          ],
        },
      );
      expect(
        errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote)).message,
        contains('/items/0'),
      );
    });

    test(
      'convergent ListPatchDelta append on a shared position stays convergent',
      () {
        final local = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>[
              <String, Object?>{'op': 'append', 'item': 'same', 'index': 0},
            ],
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>[
              <String, Object?>{'op': 'append', 'item': 'same', 'index': 0},
            ],
          },
        );
        expect(
          okPatch(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
          isA<ZorphyPatch<Doc>>(),
        );
      },
    );

    test(
      'divergent ListPatchDelta replaceAll on a shared position conflicts',
      () {
        // A replaceAll op carries its target position so the resolver addresses
        // it and reads its replacement through _opValue's replaceAll arm
        // (lines 242-243); two sides replacing with different entries conflict.
        final local = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>[
              <String, Object?>{
                'op': 'replaceAll',
                'items': ['L'],
                'index': 0,
              },
            ],
          },
        );
        final remote = DeltaWirePatch(
          paths: <String>{'/items/0'},
          wire: <String, Object?>{
            'items': <Object?>[
              <String, Object?>{
                'op': 'replaceAll',
                'items': ['R'],
                'index': 0,
              },
            ],
          },
        );
        expect(
          errFailure(zfaMergeThreeWay<Doc>(local: local, remote: remote))
              .message,
          contains('/items/0'),
        );
      },
    );

    test('convergent ListPatchDelta replaceAll on a shared position stays convergent', () {
      final local = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'op': 'replaceAll',
              'items': ['same'],
              'index': 0,
            },
          ],
        },
      );
      final remote = DeltaWirePatch(
        paths: <String>{'/items/0'},
        wire: <String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'op': 'replaceAll',
              'items': ['same'],
              'index': 0,
            },
          ],
        },
      );
      expect(
        okPatch(zfaMergeThreeWay<Doc>(local: local, remote: remote)),
        isA<ZorphyPatch<Doc>>(),
      );
    });
  });

  group('the outbox key digest (zfaPrincipalKeyWireDigest)', () {
    test('is the kernel canonical key text: sorted by name, every value '
        'kind-tagged, so key-map order is not part of the key', () {
      // The exact wire form a backend must reproduce to serve findByKey for a
      // key the outbox queued: the one digest the kernel keys rows by, so an
      // outbox row, a store bucket and a link frame cannot disagree.
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{
          'tenantId': 't1',
          'id': 'ord1',
        }),
        'm{"id":s"ord1","tenantId":s"t1"}',
      );
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{'id': 'ord1'}),
        'm{"id":s"ord1"}',
      );
      // A key with no fields is a stable digest, not a crash.
      expect(zfaPrincipalKeyWireDigest(const <String, Object?>{}), 'm{}');
    });

    test('is injective: separator characters inside a name or value cannot '
        'forge another key', () {
      // A `name=value` joined by `&` escapes neither side, so these pairs used
      // to share a digest and findByKey could serve one entity's entry to
      // another entity's enqueue.
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{'a': 'x&b=y'}),
        isNot(zfaPrincipalKeyWireDigest(<String, Object?>{'a': 'x', 'b': 'y'})),
      );
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{'a=b': 'v'}),
        isNot(zfaPrincipalKeyWireDigest(<String, Object?>{'a': 'b=v'})),
      );
    });

    test('tags the value kind, so an int key and the same-looking String key '
        'are different keys', () {
      // Stringifying the values made the row `1` and the row `'1'` one key, so
      // an edit of either replaced the other's queued entry.
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{'n': 1}),
        isNot(zfaPrincipalKeyWireDigest(<String, Object?>{'n': '1'})),
      );
      expect(zfaPrincipalKeyWireDigest(<String, Object?>{'n': 1}), 'm{"n":i1}');
      expect(
        zfaPrincipalKeyWireDigest(<String, Object?>{'n': '1'}),
        'm{"n":s"1"}',
      );
    });
  });

  group('ZfaSyncOutbox', () {
    test('starts empty', () async {
      final outbox = newOutbox();
      expect(await outbox.isEmpty, isTrue);
      expect(await outbox.pendingCount, 0);
    });

    test(
      'enqueue refuses a cancelled context before touching the queue',
      () async {
        final outbox = newOutbox();
        await expectLater(
          outbox.enqueue(
            'd1',
            const DocPatch(<String, Object?>{'title': 'A'}),
            requestId: 'req-1',
            context: cancelledContext(),
          ),
          throwsA(isA<ZfaContextAbortedException>()),
        );
        expect(await outbox.pendingCount, 0);
      },
    );

    test('flush refuses a cancelled context', () async {
      final outbox = newOutbox();
      // A cancelled context is the context's typed failure on the Result
      // channel (issue #691): flush answers Err, it does not throw.
      final outcome = await outbox.flush(
        const <String, ZorphyPatch<Doc>>{},
        context: cancelledContext(),
      );
      expect(
        outcome.isErr,
        isTrue,
        reason:
            'a cancelled context must surface as a typed Err, not a '
            'thrown ZfaContextAbortedException',
      );
      expect(outcome.errorOrNull?.code, cancelledContext().abortFailure?.code);
    });

    test('resolve refuses a cancelled context', () async {
      final outbox = newOutbox();
      final outcome = await outbox.resolve(
        const <String, ZorphyPatch<Doc>>{},
        context: cancelledContext(),
      );
      expect(outcome.isErr, isTrue);
      expect(outcome.errorOrNull?.code, cancelledContext().abortFailure?.code);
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
        (tick) => tick.pushed,
        (f) => fail('expected flush Ok, got $f'),
      );
      expect(merged['d1']!.toWire(), <String, Object?>{'title': 'A'});
      expect(await outbox.isEmpty, isTrue);
    });

    test('an empty patch enqueues nothing and notifies no listener', () async {
      final outbox = newOutbox();
      var notified = 0;
      outbox.onEnqueued(() => notified++);

      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{}),
        requestId: 'req-1',
      );

      expect(await outbox.pendingCount, 0);
      expect(notified, 0, reason: 'a no-op enqueue must not wake a drainer');
    });

    test(
      'an empty patch never rewrites a queued entry or renotifies',
      () async {
        final outbox = newOutbox();
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        var notified = 0;
        outbox.onEnqueued(() => notified++);

        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{}),
          requestId: 'req-2',
        );

        expect(notified, 0);
        expect(await outbox.pendingCount, 1);
        final flushed = await outbox.flush(const <String, ZorphyPatch<Doc>>{});
        final merged = flushed.fold(
          (tick) => tick.pushed,
          (f) => fail('expected flush Ok, got $f'),
        );
        expect(merged['d1']!.toWire(), <String, Object?>{'title': 'A'});
      },
    );

    test(
      'a throwing onEnqueued listener is reported to the zone, enqueue still '
      'succeeds and every remaining listener runs',
      () async {
        final outbox = newOutbox();
        final calls = <String>[];
        final errors = <Object>[];
        outbox.onEnqueued(() {
          calls.add('first');
          throw StateError('listener boom');
        });
        outbox.onEnqueued(() => calls.add('second'));
        outbox.onEnqueued(() => calls.add('third'));

        final enqueueError = await runZoned(
          () async {
            try {
              await outbox.enqueue(
                'd1',
                const DocPatch(<String, Object?>{'title': 'A'}),
                requestId: 'req-1',
              );
              return null;
            } on Object catch (error) {
              return error;
            }
          },
          zoneSpecification: ZoneSpecification(
            handleUncaughtError: (self, parent, zone, error, stackTrace) {
              errors.add(error);
            },
          ),
        );

        // The entry was durably written before the listeners ran, so the
        // enqueue must answer normally even though one listener threw...
        expect(
          enqueueError,
          isNull,
          reason: 'a listener must not fail enqueue',
        );
        expect(await outbox.pendingCount, 1);
        // ...every listener ran, in registration order...
        expect(calls, <String>['first', 'second', 'third']);
        // ...and the thrown error was reported to the zone, not swallowed.
        expect(errors.single, isA<StateError>());
      },
    );

    test('retire keeps an entry an enqueue recomposed after resolve read it '
        '(ZFC-C1, #153)', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
      );
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );

      // The push half of a drain: resolve what is queued, then push.
      final drain = (await outbox.resolve(const <String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
      // An edit lands while the push is in flight. It composes onto the queued
      // entry and keeps its id, so the id alone would retire an edit the push
      // never carried.
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'req-2',
      );

      await outbox.retire(drain);

      // The composed edit is still pending: the next drain pushes it.
      expect(await outbox.pendingCount, 1);
      final stillQueued = (await storage.readPending()).single;
      expect(stillQueued.entryId, drain.entryIds.single);
      expect(stillQueued.patchWire, <String, Object?>{
        'title': 'A',
        'body': 'B',
      });
    });

    test('flush caps the drain at the limit and leaves the rest pending', () async {
      final storage = InMemoryOutboxStorage();
      var createdAt = 0;
      final outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
        createdAtMillis: () => createdAt++,
      );
      for (final id in <String>['d1', 'd2', 'd3']) {
        await outbox.enqueue(
          id,
          DocPatch(<String, Object?>{'title': id}),
          requestId: 'req-$id',
        );
      }

      final firstPage = await outbox.flush(
        <String, ZorphyPatch<Doc>>{},
        limit: 2,
      );

      // A bounded flush drains the oldest page and leaves the tail queued, so a
      // caller pages forward instead of retiring a queue it never decoded.
      expect(
        firstPage.fold((tick) => tick.pushed.keys.toList(), (f) => fail('$f')),
        <String>['d1', 'd2'],
      );
      expect(await outbox.pendingCount, 1);
      final secondPage = await outbox.flush(
        <String, ZorphyPatch<Doc>>{},
        limit: 5,
      );
      expect(
        secondPage.fold((tick) => tick.pushed.keys.toList(), (f) => fail('$f')),
        <String>['d3'],
      );
      expect(await outbox.isEmpty, isTrue);
    });

    test('resolve with limit 0 reads no storage and drains nothing', () async {
      final storage = CountingOutboxStorage();
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );

      // Whole-queue path: no readPending for a page that cannot hold anything.
      final wholeQueue = await outbox.resolve(
        const <String, ZorphyPatch<Doc>>{},
        limit: 0,
      );
      expect(
        wholeQueue.fold(
          (drain) => drain.entries.isEmpty && drain.patches.isEmpty,
          (f) => fail('$f'),
        ),
        isTrue,
      );
      expect(storage.readPendingCalls, 0);

      // Due path: no readDue either.
      final due = await outbox.resolve(
        const <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 0,
        limit: 0,
      );
      expect(
        due.fold(
          (drain) => drain.entries.isEmpty && drain.patches.isEmpty,
          (f) => fail('$f'),
        ),
        isTrue,
      );
      expect(storage.readDueCalls, 0);
      // Nothing was retired: the queued entry survives an empty drain.
      expect(await outbox.pendingCount, 1);
    });

    test('resolve rejects a negative limit without reading storage', () async {
      final storage = CountingOutboxStorage();
      final outbox = newOutbox(storage: storage);

      await expectLater(
        outbox.resolve(const <String, ZorphyPatch<Doc>>{}, limit: -1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'limit')),
      );
      expect(storage.readPendingCalls, 0);

      await expectLater(
        outbox.resolve(
          const <String, ZorphyPatch<Doc>>{},
          dueAtMillis: 0,
          limit: -1,
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'limit')),
      );
      expect(storage.readDueCalls, 0);
    });

    test(
      'flush with dueAtMillis pages the DUE entries through readDue',
      () async {
        final storage = CountingOutboxStorage();
        var createdAt = 0;
        var now = 1000;
        final outbox = ZfaSyncOutbox<Doc, String>(
          storage: storage,
          codec: const DocOutboxCodec(),
          createdAtMillis: () => createdAt++,
        );
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'title': 'B'}),
          requestId: 'req-2',
        );
        // A failed drain parks both behind a backoff well past `now`.
        await outbox.recordAttempt(
          failure: const NetworkFailure.fromTrusted(
            message: 'offline',
            isRetryable: true,
          ),
          nextRetryAtMillis: 5000,
        );

        final early = await outbox.flush(
          <String, ZorphyPatch<Doc>>{},
          dueAtMillis: now,
          limit: 1,
        );

        // Nothing is due, so nothing is decoded, nothing is merged and no patch
        // is retired — and the due read is the paged one, not the whole queue.
        expect(
          early.fold((tick) => tick.pushed.isEmpty, (f) => fail('$f')),
          isTrue,
        );
        expect(storage.readDueCalls, 1);
        expect(await outbox.pendingCount, 2);

        now = 5000;
        final due = await outbox.flush(
          <String, ZorphyPatch<Doc>>{},
          dueAtMillis: now,
        );
        expect(
          due.fold((tick) => tick.pushed.keys.toList(), (f) => fail('$f')),
          <String>['d1', 'd2'],
        );
        expect(await outbox.isEmpty, isTrue);
      },
    );

    test(
      'one enqueue per patch writes once and never reads or rewrites the queue '
      '(10^5 patches over 10^4 keys)',
      () async {
        // The workload #153 names: a listing refresh enqueues one patch per
        // offer across thousands of listings. A find-by-scan enqueue makes that
        // O(n²) and every stamp a whole-queue rewrite.
        final spy = CountingOutboxStorage();
        final outbox = ZfaSyncOutbox<Doc, String>(
          storage: spy,
          codec: const DocOutboxCodec(),
        );
        const keyCount = 10000;
        const patchCount = 100000;

        for (var i = 0; i < patchCount; i++) {
          await outbox.enqueue(
            'd${i % keyCount}',
            DocPatch(<String, Object?>{'title': 'v$i'}),
            requestId: 'req-$i',
          );
        }

        // One keyed lookup and one entry write per enqueue — 10^5 writes, no
        // stamps — and not one whole-queue read or rewrite to get there.
        expect(spy.findByKeyCalls, patchCount);
        expect(spy.upsertCalls, patchCount);
        expect(spy.writes, patchCount);
        expect(spy.readPendingCalls, 0);
        expect(spy.readDueCalls, 0);
        expect(spy.stampCalls, 0);
        expect(await outbox.pendingCount, keyCount);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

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
          (tick) => tick.pushed,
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
        // A conflict is an Ok carrying conflicts, not a failure of the drain.
        final tick = flushed.fold(
          (value) => value,
          (failure) => fail('expected flush Ok, got $failure'),
        );
        expect(tick.pushed, isEmpty);
        expect(tick.conflicts, hasLength(1));
        final conflict = tick.conflicts.single;
        expect(conflict.failure, isA<ConflictFailure>());
        expect(conflict.failure.code, 'sync.conflict');
        expect(
          conflict.failure.message,
          'Three-way merge conflict on: /title',
          reason: 'the message names the diverging paths',
        );
        // The queue is intact for a later retry.
        expect(await outbox.pendingCount, 1);
        expect(await outbox.pendingKeys, <String>['d1']);
      },
    );

    test('failOnConflict reports the conflict beside the clean keys and keeps '
        'only the conflicting key queued', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'req-2',
      );
      await outbox.enqueue(
        'd3',
        const DocPatch(<String, Object?>{'title': 'L'}),
        requestId: 'req-3',
      );

      final resolution = await outbox.resolve(<String, ZorphyPatch<Doc>>{
        'd3': const DocPatch(<String, Object?>{'title': 'R'}),
      });
      final drain = resolution.fold(
        (d) => d,
        (f) => fail('expected resolve Ok, got $f'),
      );

      // One conflicting key no longer suppresses the rest of the drain: the
      // clean keys still merge.
      expect(drain.patches.keys, unorderedEquals(<String>['d1', 'd2']));
      expect(drain.entryIds, hasLength(2));
      // The conflict is reported with its key and both patches, typed.
      expect(drain.conflicts, hasLength(1));
      final conflict = drain.conflicts.single;
      expect(conflict.key, 'd3');
      expect(conflict.local.toWire(), <String, Object?>{'title': 'L'});
      expect(conflict.remote.toWire(), <String, Object?>{'title': 'R'});
      expect(conflict.conflictingPaths, <String>['/title']);
      // The typed failure is derived from the recorded paths, never parsed
      // back out of a message.
      expect(conflict.failure, isA<ConflictFailure>());
      expect(conflict.failure.code, 'sync.conflict');
      expect(conflict.failure.message, 'Three-way merge conflict on: /title');

      // Retiring the drain leaves exactly the conflicting key queued.
      await outbox.retire(drain);
      expect(await outbox.pendingKeys, <String>['d3']);
    });

    test('retire answers whether every drained entry was retired', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );
      final drain = (await outbox.resolve(<String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

      // An enqueue composes onto the drained entry while its push is in
      // flight: it keeps the entry id but carries an edit the push did not,
      // so the retire must leave it pending and answer false.
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'B'}),
        requestId: 'req-2',
      );
      expect(await outbox.retire(drain), isFalse);
      expect(await outbox.pendingCount, 1);

      // A drain whose entries were already delivered retires as a no-op: an
      // id absent from the pending set is not a mid-push edit.
      final second = (await outbox.resolve(<String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
      expect(await outbox.retire(second), isTrue);
      expect(await outbox.retire(second), isTrue);
      expect(await outbox.pendingCount, 0);
    });

    test(
      'a second resolve over the same remote state reports the same conflict '
      'and resolves nothing further',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage: storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'req-2',
        );
        final remote = <String, ZorphyPatch<Doc>>{
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        };

        final first = (await outbox.resolve(remote))
            .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
        await outbox.retire(first);

        final second = (await outbox.resolve(remote))
            .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
        expect(second.patches, isEmpty);
        expect(second.entryIds, isEmpty);
        expect(second.conflicts, hasLength(1));
        expect(second.conflicts.single.key, 'd2');
        expect(second.conflicts.single.conflictingPaths, <String>['/title']);
        expect(await outbox.pendingKeys, <String>['d2']);
      },
    );

    test(
      'resolve reports every conflicting key and sorts each conflict paths',
      () async {
        final outbox = newOutbox();
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'L', 'body': 'L'}),
          requestId: 'req-1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'req-2',
        );

        final drain = (await outbox.resolve(<String, ZorphyPatch<Doc>>{
          'd1': const DocPatch(<String, Object?>{'title': 'R', 'body': 'R'}),
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        })).fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

        expect(drain.patches, isEmpty);
        expect(drain.entryIds, isEmpty);
        expect(<String>[
          for (final conflict in drain.conflicts) conflict.key,
        ], unorderedEquals(<String>['d1', 'd2']));
        final d1 = drain.conflicts.singleWhere(
          (conflict) => conflict.key == 'd1',
        );
        expect(d1.conflictingPaths, <String>['/body', '/title']);
      },
    );

    test(
      'flush retires the clean keys and returns them beside every conflict',
      () async {
        final storage = InMemoryOutboxStorage();
        final outbox = newOutbox(storage: storage);
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        await outbox.enqueue(
          'd2',
          const DocPatch(<String, Object?>{'title': 'L'}),
          requestId: 'req-2',
        );

        final flushed = await outbox.flush(<String, ZorphyPatch<Doc>>{
          'd2': const DocPatch(<String, Object?>{'title': 'R'}),
        });
        final tick = flushed.fold(
          (value) => value,
          (failure) => fail('expected flush Ok, got $failure'),
        );
        // The clean patches are returned, not dropped: one value for one
        // drain carries both the deliveries and the conflicts.
        expect(tick.pushed.keys, <String>['d1']);
        expect(tick.conflicts, hasLength(1));
        expect(tick.conflicts.single.key, 'd2');
        expect(tick.conflicts.single.failure.code, 'sync.conflict');
        // The clean key was retired by the flush; the conflicting one stays
        // queued for a later retry.
        expect(await outbox.pendingKeys, <String>['d2']);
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
        (tick) => tick.pushed,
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
        (tick) => tick.pushed,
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
            .fold((tick) => tick.pushed, (f) => fail('expected Ok, got $f'));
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

    test('recordAttempt keeps an entry enqueued between its read and its '
        'replace', () async {
      // A read-modify-write stamps a snapshot; an enqueue landing between the
      // read and the replace must not be overwritten by it — the one outcome
      // the class promises not to cause is losing a local edit.
      final late = ZfaOutboxEntry.fromTrusted(
        entryId: 'out-late',
        entityType: 'Doc',
        entityKeyWire: const <String, Object?>{'id': 'd2'},
        requestId: 'r-late',
        patchWire: const <String, Object?>{'title': 'late-edit'},
        createdAtMillis: 2,
        attemptCount: 0,
      );
      final storage = LateEnqueueStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'r1',
      );
      storage.armLateEnqueue(late);

      await outbox.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 500,
      );

      final pending = await storage.readPending();
      expect(pending, hasLength(2));
      final carried = pending.firstWhere((e) => e.entryId == 'out-late');
      expect(carried.patchWire, <String, Object?>{'title': 'late-edit'});
      // The late arrival took part in no drain, so the failed one did not stamp
      // it: it is still due immediately.
      expect(carried.attemptCount, 0);
      expect(carried.nextRetryAtMillis, isNull);
      final stamped = pending.firstWhere((e) => e.entryId != 'out-late');
      expect(stamped.attemptCount, 1);
      expect(stamped.nextRetryAtMillis, 500);
      expect(stamped.lastError, 'offline');
    });
  });

  group('zfaDecodeOutboxEntry', () {
    test('a row persisted before #110 decodes with zero attempts and stays '
        'due', () {
      // The wire shape a previous release wrote: no attemptCount, no
      // nextRetryAtMillis, no lastError.
      final outcome = zfaDecodeOutboxEntry(<String, Object?>{
        'entryId': 'legacy-1',
        'entityType': 'Doc',
        'entityKeyWire': <String, Object?>{'id': 'd1'},
        'requestId': 'r1',
        'patchWire': <String, Object?>{'title': 'offline edit'},
        'createdAtMillis': 12,
      });

      final entry = outcome.fold(
        (value) => value,
        (violations) => fail('expected Ok, got $violations'),
      );
      expect(entry.attemptCount, 0);
      expect(entry.nextRetryAtMillis, isNull);
      expect(entry.lastError, isNull);
      // The queued local patch is what a rejected legacy row would have lost.
      expect(entry.patchWire, <String, Object?>{'title': 'offline edit'});
      expect(entry.createdAtMillis, 12);
    });

    test('a row this release wrote decodes unchanged', () {
      final current = ZfaOutboxEntry.fromTrusted(
        entryId: 'current-1',
        entityType: 'Doc',
        entityKeyWire: const <String, Object?>{'id': 'd1'},
        requestId: 'r1',
        patchWire: const <String, Object?>{'title': 'A'},
        createdAtMillis: 0,
        attemptCount: 2,
        nextRetryAtMillis: 900,
        lastError: 'offline',
      );

      final entry = zfaDecodeOutboxEntry(current.toWire()).fold(
        (value) => value,
        (violations) => fail('expected Ok, got $violations'),
      );

      expect(entry, current);
    });
  });

  group('shared-storage isolation by entity type', () {
    test(
      'counts, emptiness and key listings see only this entity type',
      () async {
        final storage = InMemoryOutboxStorage();
        final docs = newOutbox(storage: storage);
        final memos = newMemoOutbox(storage: storage);

        await memos.enqueue(
          'm1',
          const MemoPatch(<String, Object?>{'text': 'B'}),
          requestId: 'req-m1',
        );

        // The shared storage holds one entry, but it belongs to Memo: a Doc
        // outbox over the same storage is still empty.
        expect(await storage.readPending(), hasLength(1));
        expect(await docs.isEmpty, isTrue);
        expect(await docs.pendingCount, 0);
        expect(await docs.pendingKeys, isEmpty);

        await docs.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-d1',
        );

        expect(await docs.isEmpty, isFalse);
        expect(await docs.pendingCount, 1);
        expect(await docs.pendingKeys, <String>['d1']);
        expect(await memos.pendingCount, 1);
        expect(await memos.pendingKeys, <String>['m1']);
      },
    );

    test(
      'nextAttempt ignores attempts recorded by another entity type',
      () async {
        final storage = InMemoryOutboxStorage();
        final docs = newOutbox(storage: storage);
        final memos = newMemoOutbox(storage: storage);
        await memos.enqueue(
          'm1',
          const MemoPatch(<String, Object?>{'text': 'B'}),
          requestId: 'req-m1',
        );
        await memos.recordAttempt(
          failure: const NetworkFailure.fromTrusted(
            message: 'offline',
            isRetryable: true,
          ),
          nextRetryAtMillis: 500,
        );

        // Memo's entry attempted once; Doc has no entries, so its next attempt
        // is still the first one.
        expect(await docs.nextAttempt, 0);

        await docs.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-d1',
        );
        // A queued, never-attempted entry is the first attempt: 1.
        expect(await docs.nextAttempt, 1);
        await docs.recordAttempt(
          failure: const NetworkFailure.fromTrusted(
            message: 'offline',
            isRetryable: true,
          ),
          nextRetryAtMillis: 900,
        );
        expect(await docs.nextAttempt, 2);
        // Memo did not attempt again: its own count is unchanged.
        expect(await memos.nextAttempt, 2);
      },
    );

    test('recordAttempt stamps only this entity type', () async {
      final storage = InMemoryOutboxStorage();
      final docs = newOutbox(storage: storage);
      final memos = newMemoOutbox(storage: storage);
      await memos.enqueue(
        'm1',
        const MemoPatch(<String, Object?>{'text': 'B'}),
        requestId: 'req-m1',
      );
      await docs.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-d1',
      );

      await docs.recordAttempt(
        failure: const NetworkFailure.fromTrusted(
          message: 'doc offline',
          isRetryable: true,
        ),
        nextRetryAtMillis: 700,
      );

      final pending = await storage.readPending();
      final doc = pending.singleWhere((entry) => entry.entityType == 'Doc');
      final memo = pending.singleWhere((entry) => entry.entityType == 'Memo');
      expect(doc.attemptCount, 1);
      expect(doc.nextRetryAtMillis, 700);
      expect(doc.lastError, 'doc offline');
      // The other entity's entry took part in no failed Doc drain.
      expect(memo.attemptCount, 0);
      expect(memo.nextRetryAtMillis, isNull);
      expect(memo.lastError, isNull);
    });

    test('a due read pages THIS entity type, not the oldest entries overall', () async {
      final storage = InMemoryOutboxStorage();
      var createdAt = 0;
      int tick() => createdAt++;
      final memos = ZfaSyncOutbox<Memo, String>(
        storage: storage,
        codec: const MemoOutboxCodec(),
        createdAtMillis: tick,
      );
      final docs = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
        createdAtMillis: tick,
      );
      // Memo's entry is OLDER, so an unscoped capped due read returns it first
      // and the Doc page is starved.
      await memos.enqueue(
        'm1',
        const MemoPatch(<String, Object?>{'text': 'B'}),
        requestId: 'req-m1',
      );
      await docs.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-d1',
      );

      final drain = (await docs.resolve(
        const <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 1000,
        limit: 1,
      )).fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

      expect(drain.patches.keys, <String>['d1']);
      expect(drain.entryIds, hasLength(1));
    });

    test('a due read grows its page only while this entity page is not full', () async {
      final storage = CountingOutboxStorage();
      var createdAt = 0;
      int tick() => createdAt++;
      final memos = ZfaSyncOutbox<Memo, String>(
        storage: storage,
        codec: const MemoOutboxCodec(),
        createdAtMillis: tick,
      );
      final docs = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
        createdAtMillis: tick,
      );
      // Twelve OLDER Memo entries fill the first page whole, so the Doc page is
      // not full and the read has to grow once before it can see Doc's entry.
      for (var i = 0; i < 12; i++) {
        await memos.enqueue(
          'm$i',
          MemoPatch(<String, Object?>{'text': 'B$i'}),
          requestId: 'req-m$i',
        );
      }
      await docs.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-d1',
      );

      final drain = (await docs.resolve(
        const <String, ZorphyPatch<Doc>>{},
        dueAtMillis: 1000,
        limit: 1,
      )).fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

      expect(drain.patches.keys, <String>['d1']);
      // Bounded: 8 then 16, never an uncapped read of the shared queue.
      expect(storage.readDueLimits, <int>[8, 16]);
    });

    test('resolve and retire leave another entity type untouched', () async {
      final storage = InMemoryOutboxStorage();
      final docs = newOutbox(storage: storage);
      final memos = newMemoOutbox(storage: storage);
      await docs.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-d1',
      );
      await memos.enqueue(
        'm1',
        const MemoPatch(<String, Object?>{'text': 'B'}),
        requestId: 'req-m1',
      );

      final drain = (await docs.resolve(const <String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
      // The drain carries only Doc's queued key.
      expect(drain.patches.keys, <String>['d1']);
      expect(drain.entryIds, hasLength(1));

      expect(await docs.retire(drain), isTrue);

      // Retiring Doc's drain marks only Doc's entry delivered.
      expect(await docs.isEmpty, isTrue);
      expect(await memos.pendingCount, 1);
      expect(await memos.pendingKeys, <String>['m1']);
    });
  });

  group('issue 677: per-entityType isolation on a shared outbox storage', () {
    test(
      'two entity types sharing a storage do not collide on the entry id',
      () async {
        final storage = InMemoryOutboxStorage();
        final docs = newOutbox(storage: storage);
        final memos = newMemoOutbox(storage: storage);
        // The SAME request id and the SAME key wire (both codecs encode a key
        // as {'id': key}, so key '1' digests identically for Doc and Memo).
        // Without the entity type in the entry id both outboxes would mint one
        // id and the second enqueue would replace the first entry.
        await docs.enqueue(
          '1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-shared',
        );
        await memos.enqueue(
          '1',
          const MemoPatch(<String, Object?>{'text': 'B'}),
          requestId: 'req-shared',
        );

        // Both entries survive, each carrying its own entity type's patch.
        expect(await docs.pendingCount, 1);
        expect(await memos.pendingCount, 1);
        expect(await docs.pendingKeys, <String>['1']);
        expect(await memos.pendingKeys, <String>['1']);

        final docEntry = (await storage.readPending()).singleWhere(
          (entry) => entry.entityType == 'Doc',
        );
        final memoEntry = (await storage.readPending()).singleWhere(
          (entry) => entry.entityType == 'Memo',
        );
        expect(docEntry.entryId, isNot(memoEntry.entryId));
        expect(docEntry.requestId, 'req-shared');
        expect(memoEntry.requestId, 'req-shared');
      },
    );

    test(
      'two entity types sharing a storage keep independent pull cursors',
      () async {
        final storage = InMemoryOutboxStorage();
        final docs = newOutbox(storage: storage);
        final memos = newMemoOutbox(storage: storage);

        await docs.saveCursor('doc-base');
        await memos.saveCursor('memo-base');

        // Each outbox reads back its own cursor: a shared storage must not
        // let one entity type's pull base overwrite the other's.
        expect(await docs.loadCursor(), 'doc-base');
        expect(await memos.loadCursor(), 'memo-base');

        // Advancing one does not move the other.
        await docs.saveCursor('doc-base-2');
        expect(await docs.loadCursor(), 'doc-base-2');
        expect(await memos.loadCursor(), 'memo-base');
      },
    );
  });

  group('serialized mutations over an async storage', () {
    test('two concurrent enqueues for one key compose both patches', () async {
      // A read-modify-write over an async backend: both enqueues read the same
      // queued entry, compose independently, and the second write replaces the
      // first unless the mutations run one at a time.
      final storage = DelayedOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );

      await Future.wait(<Future<void>>[
        outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'body': 'B'}),
          requestId: 'req-2',
        ),
        outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'note': 'C'}),
          requestId: 'req-3',
        ),
      ]);

      final pending = await storage.readPending();
      expect(pending, hasLength(1));
      expect(pending.single.patchWire, <String, Object?>{
        'title': 'A',
        'body': 'B',
        'note': 'C',
      });
    });

    test('an enqueue racing a retire is never deleted by it '
        '(enqueue starts first)', () async {
      final storage = DelayedOutboxStorage(
        InMemoryOutboxStorage(),
        // The delete lands well after the enqueue's write has landed: the
        // window the lost-update race needs.
        markDeliveredDelay: const Duration(milliseconds: 20),
      );
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );
      final drain = (await outbox.resolve(const <String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

      // Both mutations start before either finishes: the enqueue composes onto
      // the drained entry while the retire reads and deletes it.
      final enqueue = outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'req-2',
      );
      final retire = outbox.retire(drain);

      await enqueue;
      expect(
        await retire,
        isFalse,
        reason: 'the entry changed mid-retire, so it must stay pending',
      );
      final pending = await storage.readPending();
      expect(pending.single.patchWire, <String, Object?>{
        'title': 'A',
        'body': 'B',
      });
    });

    test('an enqueue racing a retire is never deleted by it '
        '(retire starts first)', () async {
      final storage = DelayedOutboxStorage(
        InMemoryOutboxStorage(),
        markDeliveredDelay: const Duration(milliseconds: 20),
      );
      final outbox = newOutbox(storage: storage);
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'title': 'A'}),
        requestId: 'req-1',
      );
      final drain = (await outbox.resolve(const <String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));

      final retire = outbox.retire(drain);
      final enqueue = outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'req-2',
      );

      expect(await retire, isTrue);
      await enqueue;
      // The retire deleted the drained entry first, so the enqueue queued a
      // fresh pending entry carrying its own patch.
      final pending = await storage.readPending();
      expect(pending.single.patchWire, <String, Object?>{'body': 'B'});
      expect(pending.single.requestId, 'req-2');
    });

    test('a storage error in one mutation does not poison the tail', () async {
      final storage = FailingOnceOutboxStorage(InMemoryOutboxStorage());
      final outbox = newOutbox(storage: storage);

      storage.failUpsert = true;
      await expectLater(
        outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        ),
        throwsA(isA<StateError>()),
      );
      // The failed enqueue left the tail usable: the next one runs and writes.
      await outbox.enqueue(
        'd1',
        const DocPatch(<String, Object?>{'body': 'B'}),
        requestId: 'req-2',
      );
      expect(await outbox.pendingCount, 1);

      final drain = (await outbox.resolve(const <String, ZorphyPatch<Doc>>{}))
          .fold((d) => d, (f) => fail('expected resolve Ok, got $f'));
      storage.failMarkDelivered = true;
      await expectLater(outbox.retire(drain), throwsA(isA<StateError>()));
      // The entry a failed retire did not delete is still queued.
      expect(await outbox.pendingCount, 1);

      storage.failStampAttempt = true;
      await expectLater(
        outbox.recordAttempt(
          failure: const NetworkFailure.fromTrusted(
            message: 'offline',
            isRetryable: true,
          ),
          nextRetryAtMillis: 500,
        ),
        throwsA(isA<StateError>()),
      );
      // The tail survived the third failure too.
      await outbox.enqueue(
        'd2',
        const DocPatch(<String, Object?>{'title': 'C'}),
        requestId: 'req-3',
      );
      expect(await outbox.pendingCount, 2);
    });
  });
}

/// A [ZfaOutboxStorage] adapter that answers every operation on the event loop,
/// like a real async backend (SQLite, IndexedDB, a file): each call yields
/// before it reaches the wrapped storage, so two outbox mutations started
/// together interleave at every await boundary exactly as they would there.
///
/// The per-operation delays hold open the window a race needs:
/// [markDeliveredDelay] stretches retire's delete while an enqueue's write
/// lands in between.
final class DelayedOutboxStorage implements ZfaOutboxStorage {
  DelayedOutboxStorage(
    this._inner, {
    this.readDelay = const Duration(milliseconds: 1),
    this.writeDelay = const Duration(milliseconds: 1),
    this.readPendingDelay = const Duration(milliseconds: 1),
    this.markDeliveredDelay = const Duration(milliseconds: 1),
  });

  final ZfaOutboxStorage _inner;
  final Duration readDelay;
  final Duration writeDelay;
  final Duration readPendingDelay;
  final Duration markDeliveredDelay;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) async {
    await Future<void>.delayed(writeDelay);
    await _inner.enqueue(entry);
  }

  @override
  Future<void> upsert(ZfaOutboxEntry entry) async {
    await Future<void>.delayed(writeDelay);
    await _inner.upsert(entry);
  }

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) async {
    await Future<void>.delayed(readDelay);
    return _inner.findByKey(entityType, entityKeyWire);
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() async {
    await Future<void>.delayed(readPendingDelay);
    return _inner.readPending();
  }

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) async {
    await Future<void>.delayed(readDelay);
    return _inner.readDue(nowMillis, limit: limit);
  }

  @override
  Future<void> markDelivered(String entryId) async {
    await Future<void>.delayed(markDeliveredDelay);
    await _inner.markDelivered(entryId);
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) async {
    await Future<void>.delayed(writeDelay);
    await _inner.stampAttempt(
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

/// A [ZfaOutboxStorage] whose armed write fails exactly once, so a test can
/// prove that a failed mutation does not poison the outbox's serialization
/// tail for the operations queued after it.
final class FailingOnceOutboxStorage implements ZfaOutboxStorage {
  FailingOnceOutboxStorage(this._inner);

  final ZfaOutboxStorage _inner;
  bool failUpsert = false;
  bool failMarkDelivered = false;
  bool failStampAttempt = false;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) => _inner.enqueue(entry);

  @override
  Future<void> upsert(ZfaOutboxEntry entry) {
    if (failUpsert) {
      failUpsert = false;
      return Future<void>.error(StateError('upsert failed'));
    }
    return _inner.upsert(entry);
  }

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
    if (failMarkDelivered) {
      failMarkDelivered = false;
      return Future<void>.error(StateError('markDelivered failed'));
    }
    return _inner.markDelivered(entryId);
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) {
    if (failStampAttempt) {
      failStampAttempt = false;
      return Future<void>.error(StateError('stampAttempt failed'));
    }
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

/// A [ZfaOutboxStorage] whose write lands while
/// [ZfaSyncOutbox.recordAttempt] is stamping.
///
/// [armLateEnqueue] makes one entry land immediately *after* the next
/// [readPending] has taken its snapshot — the await window a stamp's
/// read-modify-write leaves open, and the one that decides whether the write is
/// silently overwritten.
final class LateEnqueueStorage implements ZfaOutboxStorage {
  LateEnqueueStorage(this._inner);

  final ZfaOutboxStorage _inner;
  ZfaOutboxEntry? _armed;
  bool _arrived = false;

  /// Arms a one-shot [entry] to land once the next [readPending] returned.
  void armLateEnqueue(ZfaOutboxEntry entry) {
    _armed = entry;
    _arrived = false;
  }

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
  Future<List<ZfaOutboxEntry>> readPending() async {
    final snapshot = await _inner.readPending();
    final armed = _armed;
    if (armed != null && !_arrived) {
      _arrived = true;
      await _inner.enqueue(armed);
    }
    return snapshot;
  }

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
  Future<void> saveCursor(String cursor) => _inner.saveCursor(cursor);
  @override
  Future<void> clearCursor() => _inner.clearCursor();
}

/// A [ZfaOutboxStorage] that counts the calls an enqueue makes, so the cost of
/// the write path is asserted instead of assumed (ZFC-C1, #153).
///
/// [writes] is what the acceptance criterion bounds: the write primitives, not
/// the lookups. A backend that answered an enqueue by reading and rewriting the
/// whole queue would show up as a [readPendingCalls] above zero.
final class CountingOutboxStorage implements ZfaOutboxStorage {
  final InMemoryOutboxStorage _inner = InMemoryOutboxStorage();

  int findByKeyCalls = 0;
  int upsertCalls = 0;
  int enqueueCalls = 0;
  int readPendingCalls = 0;
  int readDueCalls = 0;
  int stampCalls = 0;
  int markDeliveredCalls = 0;

  /// The `limit` of every [readDue] call, in order, so a drain's page growth is
  /// asserted from the calls it made instead of inferred from its result.
  final List<int?> readDueLimits = <int?>[];

  /// The write primitives, whatever path reached them.
  int get writes =>
      enqueueCalls + upsertCalls + stampCalls + markDeliveredCalls;

  @override
  Future<void> enqueue(ZfaOutboxEntry entry) {
    enqueueCalls++;
    return _inner.enqueue(entry);
  }

  @override
  Future<void> upsert(ZfaOutboxEntry entry) {
    upsertCalls++;
    return _inner.upsert(entry);
  }

  @override
  Future<ZfaOutboxEntry?> findByKey(
    String entityType,
    Map<String, Object?> entityKeyWire,
  ) {
    findByKeyCalls++;
    return _inner.findByKey(entityType, entityKeyWire);
  }

  @override
  Future<List<ZfaOutboxEntry>> readPending() {
    readPendingCalls++;
    return _inner.readPending();
  }

  @override
  Future<List<ZfaOutboxEntry>> readDue(int nowMillis, {int? limit}) {
    readDueCalls++;
    readDueLimits.add(limit);
    // A page that stops growing turns the drain's growth loop into an
    // endless microtask chain that starves the test timeout. Fail fast
    // instead: no honest drain needs anywhere near this many reads.
    if (readDueLimits.length >= 100) {
      throw StateError('readDue called 100 times: the page is not growing');
    }
    return _inner.readDue(nowMillis, limit: limit);
  }

  @override
  Future<void> markDelivered(String entryId) {
    markDeliveredCalls++;
    return _inner.markDelivered(entryId);
  }

  @override
  Future<void> stampAttempt(
    Iterable<String> entryIds, {
    required int attemptDelta,
    required int nextRetryAtMillis,
    required String lastError,
  }) {
    stampCalls++;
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
