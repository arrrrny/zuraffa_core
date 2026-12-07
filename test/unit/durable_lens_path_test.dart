import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// ZFC-017 kill set — the JSON-Pointer surface of the four durable generated
/// parts.
///
/// Same hole as `app_failure_lens_path_test.dart`, four more times. The
/// `builtin.arith.div` rule rewrites the `/` in a pointer string to `\*`, so
/// `resolvePath('/sequence')` becomes `resolvePath('\*sequence')` and silently
/// returns null: a replaying consumer holding a pointer can no longer reach its
/// field, and no test noticed. Those mutations are 63 of the 122 survivors in
/// these files — the largest class and the reason their shards could not go
/// green.
///
/// They are real behaviour changes, so they are killed with pins rather than
/// excluded:
///  1. the map key resolves — `resolvePath(p)` is non-null;
///  2. the lens reports the pointer it was resolved by — `path == p`.
///
/// The table is committed, not derived from the generated source: a pin that
/// reads its expectations out of the artifact under test passes whatever the
/// generator emits.
const Map<String, List<String>> _pointers = <String, List<String>>{
  'ZfaWalRecord': <String>[
    '/sequence',
    '/intentName',
    '/intentDigest',
    '/wirePayload',
    '/replaySafe',
    '/status',
  ],
  'ZfaTaskRecord': <String>[
    '/taskId',
    '/taskName',
    '/taskVersion',
    '/status',
    '/initialWireInput',
  ],
  'ZfaTaskCheckpoint': <String>[
    '/taskId',
    '/taskName',
    '/taskVersion',
    '/phaseName',
    '/phaseIndex',
    '/status',
    '/wireInput',
    '/wireOutput',
    '/traceId',
  ],
  'ZfaIdempotencyRecord': <String>[
    '/requestId',
    '/ownerId',
    '/leaseExpiresAtMillis',
    '/status',
    '/replayPolicy',
    '/wireOutput',
    '/partialOutput',
    '/completedAtMillis',
  ],
  'ZfaOutboxEntry': <String>[
    '/entryId',
    '/entityType',
    '/entityKeyWire',
    '/requestId',
    '/patchWire',
    '/createdAtMillis',
  ],
};

/// Each record type's `resolvePath`, type-erased so one loop drives them all.
/// A record dropped from this map is a record whose pointers go unpinned, so
/// the count is asserted below.
final Map<String, ZorphyLens<Object?, Object?>? Function(String)> _resolvers =
    <String, ZorphyLens<Object?, Object?>? Function(String)>{
      'ZfaWalRecord': ZfaWalRecord.resolvePath,
      'ZfaTaskRecord': ZfaTaskRecord.resolvePath,
      'ZfaTaskCheckpoint': ZfaTaskCheckpoint.resolvePath,
      'ZfaIdempotencyRecord': ZfaIdempotencyRecord.resolvePath,
      'ZfaOutboxEntry': ZfaOutboxEntry.resolvePath,
    };

void main() {
  test('the table covers every durable record that exposes resolvePath', () {
    expect(_resolvers.keys.toSet(), _pointers.keys.toSet());
    expect(_resolvers, hasLength(5));
  });

  group('durable resolvePath pins the JSON-Pointer of every field', () {
    for (final entry in _pointers.entries) {
      final resolver = _resolvers[entry.key]!;
      for (final pointer in entry.value) {
        test('${entry.key}.resolvePath($pointer)', () {
          final lens = resolver(pointer);
          expect(
            lens,
            isNotNull,
            reason:
                'the generated map key no longer matches $pointer — a consumer '
                'holding the pointer cannot reach ${entry.key}',
          );
          expect(
            lens!.path,
            pointer,
            reason: 'the lens must report the pointer it resolves by',
          );
        });
      }
    }
  });

  test('an unknown pointer resolves to null, never to a neighbour', () {
    for (final entry in _resolvers.entries) {
      expect(
        entry.value('/notAField'),
        isNull,
        reason: '${entry.key} must not resolve a pointer it does not declare',
      );
      expect(entry.value(''), isNull, reason: '${entry.key} must reject ""');
    }
  });
}
