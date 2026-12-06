import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

/// The equality matrix for [ZfaIdempotencyRecord] (ZFC-017 mutation gate).
///
/// `zfa_idempotency_store.zorphy.dart` builds `operator ==` as one `&&` chain
/// over eight fields. Every store test compares records that agree on all eight,
/// so a weakened conjunction — `&&` turned into `||`, or a conjunct deleted —
/// still satisfies them: the generated value equality is only exercised in the
/// "everything matches" direction.
///
/// This suite pins the other direction: a record that differs in exactly one
/// field must not equal the base, so each conjunct is load-bearing.
void main() {
  final base = ZfaIdempotencyRecord.fromTrusted(
    requestId: 'ChargeCard:ord-1',
    ownerId: 'worker-a',
    leaseExpiresAtMillis: 2000,
    status: ZfaIdempotencyStatus.inFlight,
    replayPolicy: ZfaReplayPolicy.unsafe,
    wireOutput: <String, Object?>{'etag': 'v2'},
    partialOutput: <String, Object?>{'intentId': 'pi_1'},
    completedAtMillis: 1999,
  );

  /// [variant] must differ from [base] in exactly one field.
  void expectDistinct(String field, ZfaIdempotencyRecord variant) {
    expect(
      variant,
      isNot(equals(base)),
      reason:
          'ZfaIdempotencyRecord equality ignores "$field": a record that '
          'differs only in this field compares equal, so the generated `==` '
          'does not carry that field',
    );
  }

  group('ZfaIdempotencyRecord value equality is field-complete', () {
    test('a fully identical record compares equal (control)', () {
      expect(
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'ChargeCard:ord-1',
          ownerId: 'worker-a',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.unsafe,
          wireOutput: <String, Object?>{'etag': 'v2'},
          partialOutput: <String, Object?>{'intentId': 'pi_1'},
          completedAtMillis: 1999,
        ),
        equals(base),
      );
      expect(base, equals(base));
    });

    test('requestId is part of equality', () {
      expectDistinct('requestId', base.copyWith(requestId: 'ChargeCard:ord-2'));
    });

    test('ownerId is part of equality', () {
      expectDistinct('ownerId', base.copyWith(ownerId: 'worker-b'));
    });

    test('leaseExpiresAtMillis is part of equality', () {
      expectDistinct(
        'leaseExpiresAtMillis',
        base.copyWith(leaseExpiresAtMillis: 2001),
      );
    });

    test('status is part of equality', () {
      expectDistinct(
        'status',
        base.copyWith(status: ZfaIdempotencyStatus.committed),
      );
    });

    test('replayPolicy is part of equality', () {
      // replayPolicy is not a copyWith parameter: only a fresh record can
      // change it, which is exactly why the conjunct needs an explicit probe.
      expectDistinct(
        'replayPolicy',
        ZfaIdempotencyRecord.fromTrusted(
          requestId: 'ChargeCard:ord-1',
          ownerId: 'worker-a',
          leaseExpiresAtMillis: 2000,
          status: ZfaIdempotencyStatus.inFlight,
          replayPolicy: ZfaReplayPolicy.safe,
          wireOutput: <String, Object?>{'etag': 'v2'},
          partialOutput: <String, Object?>{'intentId': 'pi_1'},
          completedAtMillis: 1999,
        ),
      );
    });

    test('wireOutput is part of equality', () {
      expectDistinct(
        'wireOutput',
        base.copyWith(wireOutput: <String, Object?>{'etag': 'v3'}),
      );
    });

    test('partialOutput is part of equality', () {
      expectDistinct(
        'partialOutput',
        base.copyWith(partialOutput: <String, Object?>{'intentId': 'pi_2'}),
      );
    });

    test('completedAtMillis is part of equality', () {
      expectDistinct(
        'completedAtMillis',
        base.copyWith(completedAtMillis: 2000),
      );
    });

    test('a null field differs from a populated one', () {
      expect(
        base.copyWith(wireOutput: null),
        isNot(equals(base)),
        reason: 'clearing wireOutput must change equality',
      );
      expect(
        base.copyWith(partialOutput: null),
        isNot(equals(base)),
        reason: 'clearing partialOutput must change equality',
      );
      expect(
        base.copyWith(completedAtMillis: null),
        isNot(equals(base)),
        reason: 'clearing completedAtMillis must change equality',
      );
    });

    test('equality does not depend on map insertion order', () {
      expect(
        base.copyWith(wireOutput: <String, Object?>{'etag': 'v2'}),
        equals(base),
      );
    });
  });
}
