import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity`.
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
  String toString() => 'Doc($id)';
}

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
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  ZorphyBoundaryResult<ZorphyPatch<Doc>> decodePatch(
    Map<String, Object?> wire,
  ) => BoundaryOk<ZorphyPatch<Doc>>(DocPatch(wire));

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Doc> patch) =>
      (patch as DocPatch).changes;
}

/// A transport that counts every remote pull.
final class CountingTransport implements ZfaSyncTransport<Doc, String> {
  int pullCount = 0;
  int pushCount = 0;

  @override
  Future<Result<ZfaSyncPull<Doc, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async {
    pullCount++;
    return Result<ZfaSyncPull<Doc, String>, AppFailure>.ok(
      ZfaSyncPull<Doc, String>(
        patches: <String, ZorphyPatch<Doc>>{},
        cursor: 'c1',
      ),
    );
  }

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Doc>> patches, {
    required String idempotencyKey,
  }) async {
    pushCount++;
    return const Result<void, AppFailure>.ok(null);
  }
}

/// A [ClockService] backed by [ZfaVirtualClock].
final class VirtualClockService implements ClockService {
  VirtualClockService(this.clock);

  final ZfaVirtualClock clock;

  @override
  DateTime now() => clock.now;

  @override
  Future<void> sleep(Duration duration) async => clock.advance(duration);
}

void main() {
  group('ZfaSyncOutbox cancellation and ZfaSyncWorker due-gate', () {
    late ZfaVirtualClock clock;
    late InMemoryOutboxStorage storage;
    late ZfaSyncOutbox<Doc, String> outbox;

    setUp(() {
      clock = ZfaVirtualClock(7);
      storage = InMemoryOutboxStorage();
      outbox = ZfaSyncOutbox<Doc, String>(
        storage: storage,
        codec: const DocOutboxCodec(),
      );
    });

    test(
      'flush with a cancelled context returns an Err, not a throw',
      () async {
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        final cancelled = ZfaContext.root(
          clock: clock,
          cancellation: CancellationToken()..cancel(),
        );

        final outcome = await outbox.flush(
          const <String, ZorphyPatch<Doc>>{},
          context: cancelled,
        );

        expect(
          outcome.isErr,
          isTrue,
          reason:
              'a cancelled context must surface as a typed Err, not a '
              'thrown ZfaContextAbortedException',
        );
        expect(
          outcome.errorOrNull?.code,
          cancelled.abortFailure?.code,
          reason: 'the Err carries the context abort failure',
        );
      },
    );

    test(
      'resolve with a cancelled context returns an Err, not a throw',
      () async {
        await outbox.enqueue(
          'd1',
          const DocPatch(<String, Object?>{'title': 'A'}),
          requestId: 'req-1',
        );
        final cancelled = ZfaContext.root(
          clock: clock,
          cancellation: CancellationToken()..cancel(),
        );

        final outcome = await outbox.resolve(
          const <String, ZorphyPatch<Doc>>{},
          context: cancelled,
        );

        expect(outcome.isErr, isTrue);
        expect(outcome.errorOrNull?.code, cancelled.abortFailure?.code);
      },
    );

    test('the worker skips the remote pull when the queue is empty', () async {
      // No entries at all: nothing to merge, nothing to push, so the
      // remote pull is skipped (the hasDue/empty short-circuit).
      final transport = CountingTransport();
      final worker = ZfaSyncWorker<Doc, String>(
        outbox: outbox,
        clock: VirtualClockService(clock),
        transport: transport,
        policy: const ZfaSyncDrainPolicy.manual(),
      );

      final outcome = await worker.tick();

      expect(transport.pullCount, 0, reason: 'an empty queue needs no fetch');
      expect(outcome.isOk, isTrue);
      expect(outcome.valueOrNull!.pushed, isEmpty);
    });
  });
}
