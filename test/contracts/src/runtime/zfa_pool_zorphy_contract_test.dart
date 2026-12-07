// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/zfa_pool.dart';

void main() {
  group('ZfaPoolStats generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaPoolStats.fromTrusted(
        allocated: 100,
        available: 101,
        queued: 102,
        maxAllocated: 103,
      );
      final clone = ZfaPoolStats.fromTrusted(
        allocated: 100,
        available: 101,
        queued: 102,
        maxAllocated: 103,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaPoolStats.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaPoolStats.fromTrusted(
        allocated: 100,
        available: 100,
        queued: 100,
        maxAllocated: 100,
      );
      expect(trusted, isA<ZfaPoolStats>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaPoolStats'));
      expect(rendered, contains('allocated'));
      expect(rendered, contains('available'));
      expect(rendered, contains('queued'));
      expect(rendered, contains('maxAllocated'));
    });
    test('resolves every declared JSON pointer', () {
      final lensAllocated = ZfaPoolStats.resolvePath('/allocated');
      expect(lensAllocated, isNotNull);
      expect(lensAllocated!.path, equals('/allocated'));
      final lensAvailable = ZfaPoolStats.resolvePath('/available');
      expect(lensAvailable, isNotNull);
      expect(lensAvailable!.path, equals('/available'));
      final lensQueued = ZfaPoolStats.resolvePath('/queued');
      expect(lensQueued, isNotNull);
      expect(lensQueued!.path, equals('/queued'));
      final lensMaxAllocated = ZfaPoolStats.resolvePath('/maxAllocated');
      expect(lensMaxAllocated, isNotNull);
      expect(lensMaxAllocated!.path, equals('/maxAllocated'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaPoolStats.fromTrusted(
        allocated: 100,
        available: 101,
        queued: 102,
        maxAllocated: 103,
      );
      final updated0 = baseline.copyWith(allocated: 200);
      expect(updated0.allocated, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(available: 201);
      expect(updated1.available, equals(201));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(queued: 202);
      expect(updated2.queued, equals(202));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(maxAllocated: 203);
      expect(updated3.maxAllocated, equals(203));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaPoolStats.fromTrusted(
        allocated: 100,
        available: 101,
        queued: 102,
        maxAllocated: 103,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['allocated'] = Object();
      final bad0 = ZfaPoolStats.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaPoolStats>>());
      expect(
        (bad0 as BoundaryErr<ZfaPoolStats>).violations.any(
          (FieldViolation v) =>
              v.path == '/allocated' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['available'] = Object();
      final bad1 = ZfaPoolStats.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaPoolStats>>());
      expect(
        (bad1 as BoundaryErr<ZfaPoolStats>).violations.any(
          (FieldViolation v) =>
              v.path == '/available' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['queued'] = Object();
      final bad2 = ZfaPoolStats.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaPoolStats>>());
      expect(
        (bad2 as BoundaryErr<ZfaPoolStats>).violations.any(
          (FieldViolation v) =>
              v.path == '/queued' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['maxAllocated'] = Object();
      final bad3 = ZfaPoolStats.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaPoolStats>>());
      expect(
        (bad3 as BoundaryErr<ZfaPoolStats>).violations.any(
          (FieldViolation v) =>
              v.path == '/maxAllocated' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaPoolStatsFields.allocated.name, equals('allocated'));
      expect(ZfaPoolStatsFields.allocated.jsonKey, equals('allocated'));
      expect(ZfaPoolStatsFields.allocated.pointer, equals('/allocated'));
      expect(ZfaPoolStatsFields.available.name, equals('available'));
      expect(ZfaPoolStatsFields.available.jsonKey, equals('available'));
      expect(ZfaPoolStatsFields.available.pointer, equals('/available'));
      expect(ZfaPoolStatsFields.queued.name, equals('queued'));
      expect(ZfaPoolStatsFields.queued.jsonKey, equals('queued'));
      expect(ZfaPoolStatsFields.queued.pointer, equals('/queued'));
      expect(ZfaPoolStatsFields.maxAllocated.name, equals('maxAllocated'));
      expect(ZfaPoolStatsFields.maxAllocated.jsonKey, equals('maxAllocated'));
      expect(ZfaPoolStatsFields.maxAllocated.pointer, equals('/maxAllocated'));
      expect(ZfaPoolStatsFields.all.length, 4);
      expect(ZfaPoolStatsFields.all.first.name, equals('allocated'));
      expect(
        ZfaPoolStatsFields.all.map((f) => f.name).toSet(),
        equals(<String>{'allocated', 'available', 'queued', 'maxAllocated'}),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaPoolStatsMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaPoolStatsMockData.single(seed: 3)));
      final seededList = ZfaPoolStatsMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaPoolStatsMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaPoolStatsMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaPoolStatsMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaPoolStatsMockData.single(seed: 3)),
      );
      expect(
        ZfaPoolStatsMockData.single(seed: 3),
        isNot(equals(ZfaPoolStatsMockData.single(seed: 9))),
      );
    });
  });
}
