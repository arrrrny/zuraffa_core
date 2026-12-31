import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';

import '../../unit/store/fixtures.dart';

ArgumentError _refusal(void Function() call) {
  try {
    call();
  } on ArgumentError catch (error) {
    return error;
  }
  fail('expected an ArgumentError');
}

ZfaProfileScope _work() => ZfaProfileScope.named('work');
ZfaProfileScope _home() => ZfaProfileScope.named('home');

ZfaWalRecord _walRecord(int sequence) => ZfaWalRecord.fromTrusted(
  sequence: sequence,
  intentName: 'TestIntent',
  intentDigest: 'digest-$sequence',
  status: ZfaWalStatus.pending,
);

ZfaTaskRecord _taskRecord(String taskId) => ZfaTaskRecord.fromTrusted(
  taskId: taskId,
  taskName: 'TestTask',
  taskVersion: 1,
  status: ZfaTaskStatus.running,
  initialWireInput: const <String, Object?>{},
  ownerId: 'owner',
  leaseExpiresAtMillis: 1000,
  attemptCount: 0,
  createdAtMillis: 0,
  updatedAtMillis: 0,
);

ZfaIdempotencyRecord _idempotencyRecord(String requestId) =>
    ZfaIdempotencyRecord.fromTrusted(
      requestId: requestId,
      ownerId: 'owner',
      leaseExpiresAtMillis: 1000,
      status: ZfaIdempotencyStatus.inFlight,
      replayPolicy: ZfaReplayPolicy.safe,
    );

void main() {
  group('ZfaProfileScope', () {
    test('root is the empty namespace and qualifies nothing', () {
      expect(ZfaProfileScope.root.isRoot, isTrue);
      expect(ZfaProfileScope.root.id, '');
      expect(ZfaProfileScope.root.qualify('k'), 'k');
      expect(ZfaProfileScope.root.toString(), 'ZfaProfileScope.root');
    });

    test('named scopes are values with a path id', () {
      final scope = ZfaProfileScope.named('work');
      expect(scope.isRoot, isFalse);
      expect(scope.qualify('k'), 'work/k');
      expect(scope, ZfaProfileScope.named('work'));
      expect(scope.hashCode, ZfaProfileScope.named('work').hashCode);
      expect(scope, isNot(ZfaProfileScope.root));
      expect(scope, isNot(ZfaProfileScope.named('home')));
      expect(scope.toString(), 'ZfaProfileScope(work)');
    });

    test('child nests one segment', () {
      expect(ZfaProfileScope.root.child('a').id, 'a');
      expect(ZfaProfileScope.named('a').child('b').id, 'a/b');
      expect(ZfaProfileScope.named('a').child('b').qualify('k'), 'a/b/k');
    });

    test('rejects an empty or malformed id/segment', () {
      expect(() => ZfaProfileScope.named(''), throwsArgumentError);
      expect(() => ZfaProfileScope.named('a//b'), throwsArgumentError);
      expect(() => ZfaProfileScope.named('/a'), throwsArgumentError);
      expect(() => ZfaProfileScope.named('a/'), throwsArgumentError);
      expect(() => ZfaProfileScope.named('.'), throwsArgumentError);
      expect(() => ZfaProfileScope.named('a/..'), throwsArgumentError);
      expect(() => ZfaProfileScope.root.child(''), throwsArgumentError);
      expect(() => ZfaProfileScope.root.child('a/b'), throwsArgumentError);
      expect(() => ZfaProfileScope.root.child('..'), throwsArgumentError);
    });

    test('names the refused value, the parameter and the reason', () {
      // `throwsArgumentError` proves the refusal, never what a caller is told.
      // Each refusal carries the invalid value, the parameter name and a
      // message: a swap of any two is a diagnostic an operator has to decode.
      final cases =
          <
            String,
            ({Object? invalid, String name, String message, String input})
          >{
            'empty id': (
              invalid: '',
              name: 'id',
              message: 'must not be empty: ZfaProfileScope.root is the un-namespaced scope',
              input: '',
            ),
            'empty segment in an id': (
              invalid: '',
              name: 'id',
              message: 'must not be an empty segment',
              input: 'a//b',
            ),
            'leading separator': (
              invalid: '',
              name: 'id',
              message: 'must not be an empty segment',
              input: '/a',
            ),
            'trailing separator': (
              invalid: '',
              name: 'id',
              message: 'must not be an empty segment',
              input: 'a/',
            ),
            'relative element in an id': (
              invalid: '.',
              name: 'id',
              message: 'must be an opaque name, not a relative path element',
              input: '.',
            ),
            'parent element in an id': (
              invalid: '..',
              name: 'id',
              message: 'must be an opaque name, not a relative path element',
              input: 'a/..',
            ),
          };

      for (final entry in cases.entries) {
        final error = _refusal(() => ZfaProfileScope.named(entry.value.input));
        expect(error.invalidValue, entry.value.invalid, reason: entry.key);
        expect(error.name, entry.value.name, reason: entry.key);
        expect(error.message, entry.value.message, reason: entry.key);
      }

      final emptyChild = _refusal(() => ZfaProfileScope.root.child(''));
      expect(emptyChild.invalidValue, '');
      expect(emptyChild.name, 'segment');
      expect(emptyChild.message, 'must not be an empty segment');

      final parentChild = _refusal(() => ZfaProfileScope.root.child('..'));
      expect(parentChild.invalidValue, '..');
      expect(parentChild.name, 'segment');
      expect(
        parentChild.message,
        'must be an opaque name, not a relative path element',
      );

      final nested = _refusal(() => ZfaProfileScope.root.child('a/b'));
      expect(nested.invalidValue, 'a/b');
      expect(nested.name, 'segment');
      expect(nested.message, 'must be one non-empty path segment');
    });

    test('qualify stays injective when the key contains the separator', () {
      expect(
        ZfaProfileScope.named('a').qualify('b/c'),
        isNot(ZfaProfileScope.named('a/b').qualify('c')),
      );
      expect(
        ZfaProfileScope.named('a').qualify('b/c'),
        ZfaProfileScope.named('a').qualify('b/c'),
      );
      // The escape character itself is escaped, so no key can spell another's
      // escaped form.
      expect(
        ZfaProfileScope.named('a').qualify('b%2Fc'),
        isNot(ZfaProfileScope.named('a').qualify('b/c')),
      );
    });
  });

  group('ZfaStore profile isolation', () {
    test('profiles are isolated stores with their own lifecycle', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      final store = ZfaStore(registry: registry);
      final work = store.forProfile(_work());
      final home = store.forProfile(_home());
      expect(work, isNot(same(home)));
      expect(work.profileScope, _work());
      expect(store.profileScope, ZfaProfileScope.root);
      expect(store, isA<ZfaProfileScoped<ZfaStore>>());
      expect(work.forProfile(_work()), same(work));
      expect(store.forProfile(_work()), same(work));

      // One scope is one store whichever handle resolves it: the cache is the
      // root's, not per handle.
      expect(work.forProfile(_home()), same(home));
      expect(home.forProfile(_work()), same(work));
      expect(work.forProfile(ZfaProfileScope.root), same(store));

      final product = Product(id: 'p1', name: 'n', price: 1);
      work.upsert(ProductDescriptor.instance, product);
      expect(work.read(ProductDescriptor.instance, 'p1'), product);
      expect(
        work.forProfile(_work()).read(ProductDescriptor.instance, 'p1'),
        product,
      );
      expect(home.read(ProductDescriptor.instance, 'p1'), isNull);
      expect(store.read(ProductDescriptor.instance, 'p1'), isNull);

      store.closeProfile(_work());
      expect(
        () => work.upsert(ProductDescriptor.instance, product),
        throwsStateError,
        reason: 'a closed profile is disposed',
      );
      expect(
        store.forProfile(_work()),
        isNot(same(work)),
        reason: 'the next handle is minted fresh',
      );
      // Closing an unknown scope is a no-op.
      store.closeProfile(ZfaProfileScope.named('unknown'));
    });

    test('disposing the root disposes every profile', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      final home = store.forProfile(_home());
      store.dispose();
      expect(
        () => home.upsert(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'n', price: 1),
        ),
        throwsStateError,
      );
    });

    test('disposing a profile directly drops it so the next forProfile mints fresh', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      final work = store.forProfile(_work());
      work.dispose();
      final fresh = store.forProfile(_work());
      expect(
        fresh,
        isNot(same(work)),
        reason:
            'a disposed profile must not be cached, or the next handle is dead',
      );
      fresh.upsert(
        ProductDescriptor.instance,
        const Product(id: 'p1', name: 'n', price: 1),
      );
      expect(
        store.forProfile(_work()).read(ProductDescriptor.instance, 'p1'),
        isNotNull,
        reason:
            'the fresh handle is writable and isolated from the disposed one',
      );
    });

    test('closeProfile on a disposed root throws StateError', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      store.dispose();
      expect(
        () => store.closeProfile(_work()),
        throwsStateError,
        reason: 'a disposed root refuses every close instead of silently no-op',
      );
    });

    test('closeProfile refuses the root scope', () {
      final store = ZfaStore(
        registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
          ProductDescriptor.instance,
        ]),
      );
      expect(
        () => store.closeProfile(ZfaProfileScope.root),
        throwsArgumentError,
        reason: 'the root is released by dispose(), never by closeProfile',
      );
      // The refused call must not have torn the root down.
      expect(
        () => store.upsert(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'n', price: 1),
        ),
        returnsNormally,
      );
    });

    test(
      'disposing an already-closed profile handle does not evict the fresh one',
      () {
        final store = ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
          ]),
        );
        final work = store.forProfile(_work());
        store.closeProfile(_work());
        final fresh = store.forProfile(_work());
        work.dispose();
        expect(
          store.forProfile(_work()),
          same(fresh),
          reason: 'a stale handle dispose must not evict the live cache entry',
        );
      },
    );
  });

  group('storage profile namespaces', () {
    test('the journal partitions records per profile', () async {
      final root = InMemoryJournalStorage();
      final work = root.forProfile(_work());
      final home = root.forProfile(_home());
      expect(work.profileScope, _work());
      expect(work.forProfile(_work()), same(work));

      await work.append(_walRecord(1));
      expect(await work.readAll(), hasLength(1));
      expect(await home.readAll(), isEmpty);
      expect(await root.readAll(), isEmpty);
      expect(await work.maxSequence(), 1);
      expect(await home.maxSequence(), 0);
    });

    test('the task storage partitions records per profile', () async {
      final root = InMemoryTaskStorage();
      final work = root.forProfile(_work());
      final home = root.forProfile(_home());
      expect(work.profileScope, _work());
      expect(work.forProfile(_work()), same(work));

      await work.upsertTask(_taskRecord('t1'));
      expect(await work.loadTask('t1'), isNotNull);
      expect(await home.loadTask('t1'), isNull);
      expect(await root.loadTask('t1'), isNull);
      expect(await home.listIncompleteTasks(), isEmpty);
    });

    test('the outbox storage partitions its cursor per profile', () async {
      final root = InMemoryOutboxStorage();
      final work = root.forProfile(_work());
      final home = root.forProfile(_home());
      expect(work.profileScope, _work());
      expect(work.forProfile(_work()), same(work));

      await work.saveCursor('cursor-1');
      expect(await work.loadCursor(), 'cursor-1');
      expect(await home.loadCursor(), isNull);
      expect(await root.loadCursor(), isNull);
      await home.clearCursor();
      expect(await work.loadCursor(), 'cursor-1');
    });

    test('the idempotency storage partitions records per profile', () async {
      final root = InMemoryIdempotencyStorage();
      final work = root.forProfile(_work());
      final home = root.forProfile(_home());
      expect(work.profileScope, _work());
      expect(work.forProfile(_work()), same(work));

      final record = _idempotencyRecord('r1');
      expect(await work.tryAcquire(record, nowMillis: 0), isTrue);
      expect(await work.load('r1'), isNotNull);
      expect(await home.load('r1'), isNull);
      expect(await root.load('r1'), isNull);
    });
  });

  group('storage profile fallbacks', () {
    // A storage seam that does not opt into profiles: every member is
    // forwarded to noSuchMethod, so only the profile extension itself is
    // under test here.
    void expectRootOnly<S extends Object>(
      S storage, {
      required S Function(ZfaProfileScope scope) forProfile,
      required String typeName,
    }) {
      expect(storage, isNot(isA<ZfaProfileScoped<S>>()));
      expect(forProfile(ZfaProfileScope.root), same(storage));
      expect(
        () => forProfile(_work()),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains(typeName),
          ),
        ),
      );
    }

    test('the task storage serves root and refuses a named profile', () {
      final storage = _UnprofiledTaskStorage();
      expectRootOnly<ZfaTaskStorage>(
        storage,
        forProfile: storage.forProfile,
        typeName: 'ZfaTaskStorage',
      );
    });

    test('the outbox storage serves root and refuses a named profile', () {
      final storage = _UnprofiledOutboxStorage();
      expectRootOnly<ZfaOutboxStorage>(
        storage,
        forProfile: storage.forProfile,
        typeName: 'ZfaOutboxStorage',
      );
    });

    test('the idempotency storage serves root and refuses a named profile', () {
      final storage = _UnprofiledIdempotencyStorage();
      expectRootOnly<ZfaIdempotencyStorage>(
        storage,
        forProfile: storage.forProfile,
        typeName: 'ZfaIdempotencyStorage',
      );
    });

    test('the journal storage serves root and refuses a named profile', () {
      final storage = JsonlJournalStorage(InMemoryJournalSegment());
      expectRootOnly<ZfaJournalStorage>(
        storage,
        forProfile: storage.forProfile,
        typeName: 'ZfaJournalStorage',
      );
    });
  });

  group('ZfaWalJournal profile namespaces', () {
    test('delegates to a partitionable storage', () async {
      final journal = ZfaWalJournal(InMemoryJournalStorage());
      final work = journal.forProfile(_work());
      expect(journal.profileScope, ZfaProfileScope.root);
      expect(work.profileScope, _work());

      await work.appendWire(
        intentName: 'I',
        wirePayload: const <String, Object?>{'a': 1},
      );
      expect(await work.readAll(), hasLength(1));
      expect(await journal.readAll(), isEmpty);
    });

    test('refuses a storage that cannot be partitioned', () {
      final journal = ZfaWalJournal(
        JsonlJournalStorage(InMemoryJournalSegment()),
      );
      expect(journal.profileScope, ZfaProfileScope.root);
      expect(journal.forProfile(ZfaProfileScope.root), same(journal));
      expect(() => journal.forProfile(_work()), throwsUnsupportedError);
    });
  });
}

// Non-opting storage seams: they implement the interface but not
// ZfaProfileScoped, so the profile extension's root fallback and its refusal
// of a named scope are the only members that ever run. Every other member is
// forwarded to noSuchMethod and never called by these tests.
final class _UnprofiledTaskStorage implements ZfaTaskStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _UnprofiledOutboxStorage implements ZfaOutboxStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _UnprofiledIdempotencyStorage implements ZfaIdempotencyStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
