import 'package:test/test.dart';

import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// A storage that fails the named call, delegating everything else.
final class _FailingIdempotencyStorage implements ZfaIdempotencyStorage {
  _FailingIdempotencyStorage({
    this.failTryAcquire = false,
    this.failLoad = false,
  });

  final bool failTryAcquire;
  final bool failLoad;
  final Map<String, ZfaIdempotencyRecord> _records = {};

  @override
  Future<ZfaIdempotencyRecord?> load(String requestId) async {
    if (failLoad) throw StateError('load exploded for $requestId');
    return _records[requestId];
  }

  @override
  Future<bool> tryAcquire(
    ZfaIdempotencyRecord record, {
    required int nowMillis,
  }) async {
    if (failTryAcquire) throw StateError('tryAcquire exploded');
    if (failLoad) return false; // contend, then let the load throw below
    final existing = _records[record.requestId];
    if (existing == null) {
      _records[record.requestId] = record;
      return true;
    }
    return false;
  }

  @override
  Future<bool> renew({
    required String requestId,
    required String ownerId,
    required int newLeaseExpiresAtMillis,
  }) async => false;

  @override
  Future<void> commit(ZfaIdempotencyRecord record) async =>
      _records[record.requestId] = record;

  @override
  Future<void> release(String requestId, {required String ownerId}) async =>
      _records.remove(requestId);

  @override
  Future<int> compactExpired({required int beforeMillis}) async => 0;
}

void main() {
  group('ZfaIdempotencyStore.executeOnce bounds the storage seam', () {
    test('a throwing tryAcquire is returned as an Err, not rethrown', () async {
      final storage = _FailingIdempotencyStorage(failTryAcquire: true);
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'o');
      final clock = ZfaVirtualClock(7);

      final outcome = await store.executeOnce(
        requestId: 'r1',
        context: ZfaContext.root(clock: clock),
        encode: (value) => <String, Object?>{'v': value},
        decode: (wire) => wire['v']! as int,
        action: (_) async => const Ok<int, AppFailure>(1),
      );

      expect(
        outcome.isErr,
        isTrue,
        reason:
            'a storage throw on tryAcquire must normalize onto the '
            'Result channel',
      );
      expect(outcome.errorOrNull, isA<AppFailure>());
    });

    test('a throwing load while contending is returned as an Err, not '
        'rethrown', () async {
      final storage = _FailingIdempotencyStorage(failLoad: true);
      final store = ZfaIdempotencyStore(storage: storage, ownerId: 'o');
      final clock = ZfaVirtualClock(7);

      final outcome = await store.executeOnce(
        requestId: 'r2',
        context: ZfaContext.root(clock: clock),
        encode: (value) => <String, Object?>{'v': value},
        decode: (wire) => wire['v']! as int,
        action: (_) async => const Ok<int, AppFailure>(1),
      );

      expect(
        outcome.isErr,
        isTrue,
        reason:
            'a storage throw on the contending load must normalize '
            'onto the Result channel',
      );
      expect(outcome.errorOrNull, isA<AppFailure>());
    });
  });
}
