import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// ZFC-017 kill set — the JSON-Pointer surface of the `AppFailure` union.
///
/// `test/unit/app_failure_wire_matrix_test.dart` already pins the boundary
/// violations' `path`, but nothing asserted what `resolvePath` itself resolves
/// to. Without that pin the `onMutation` `builtin.arith.div` rule rewrites the
/// `/` in `'/requestId'` to `\*`, so the generated map key becomes
/// `'\*requestId'`: `resolvePath('/requestId')` silently returns `null` and no
/// test notices. That mutation is a real behaviour change — a consumer holding a
/// pointer can no longer reach its field — so it is killed here rather than
/// excluded as an equivalent.
///
/// Two assertions per pointer, because the mutant can land in either position:
///   1. the map key resolves — `resolvePath(p)` is non-null;
///   2. the lens it returns reports the pointer it was resolved by — `path == p`.
///
/// The table is committed rather than derived from the generated source: a pin
/// that reads its expectations out of the artifact under test passes whatever
/// the generator emits.
const Map<String, List<String>> _pointers = <String, List<String>>{
  'AppFailure': <String>[
    '/message',
    '/traceId',
    '/isRetryable',
    '/code',
    '/violations',
    '/requestId',
    '/partialOutput',
    '/failures',
    '/attemptedCompensations',
  ],
  'NetworkFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'TimeoutFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'BoundaryViolationFailure': <String>[
    '/message',
    '/violations',
    '/traceId',
    '/isRetryable',
    '/code',
  ],
  'CancelledFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'InterruptedFailure': <String>[
    '/message',
    '/traceId',
    '/isRetryable',
    '/code',
    '/requestId',
    '/partialOutput',
  ],
  'CompositeAbortFailure': <String>[
    '/message',
    '/traceId',
    '/isRetryable',
    '/code',
    '/failures',
    '/attemptedCompensations',
  ],
  'ConflictFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'NotFoundFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'PolicyDeniedFailure': <String>[
    '/message',
    '/traceId',
    '/isRetryable',
    '/code',
  ],
  'StorageFailure': <String>['/message', '/traceId', '/isRetryable', '/code'],
  'UnexpectedFailure': <String>[
    '/message',
    '/traceId',
    '/isRetryable',
    '/code',
  ],
};

/// Each variant's `resolvePath`, with the type erased so one loop drives them
/// all. Dropping a variant from this map is how a new union member would slip
/// past the pin, so the count is asserted below.
final Map<String, ZorphyLens<Object?, Object?>? Function(String)> _resolvers =
    <String, ZorphyLens<Object?, Object?>? Function(String)>{
      'AppFailure': AppFailure.resolvePath,
      'NetworkFailure': NetworkFailure.resolvePath,
      'TimeoutFailure': TimeoutFailure.resolvePath,
      'BoundaryViolationFailure': BoundaryViolationFailure.resolvePath,
      'CancelledFailure': CancelledFailure.resolvePath,
      'InterruptedFailure': InterruptedFailure.resolvePath,
      'CompositeAbortFailure': CompositeAbortFailure.resolvePath,
      'ConflictFailure': ConflictFailure.resolvePath,
      'NotFoundFailure': NotFoundFailure.resolvePath,
      'PolicyDeniedFailure': PolicyDeniedFailure.resolvePath,
      'StorageFailure': StorageFailure.resolvePath,
      'UnexpectedFailure': UnexpectedFailure.resolvePath,
    };

void main() {
  test('the table covers every variant that exposes resolvePath', () {
    expect(
      _resolvers.keys.toSet(),
      _pointers.keys.toSet(),
      reason: 'a variant with a resolver and no pointer row is unpinned',
    );
    expect(_resolvers, hasLength(12));
  });

  group('resolvePath pins the JSON-Pointer of every field', () {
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
