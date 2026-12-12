import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('InterruptedFailure.partialOutput canonical-JSON guard', () {
    final unsafe = <String, Object?>{
      'uri': Uri.parse('https://example.test/x'),
      'dateTime': DateTime(2026),
      'set': <Object?>{1, 2},
      'nan': double.nan,
      'infinity': double.infinity,
      'negativeInfinity': double.negativeInfinity,
      'exception': Exception('boom'),
      'nested': <String, Object?>{
        'a': <Object?>[
          1,
          <String, Object?>{'b': Uri.parse('x://y')},
        ],
      },
    };

    for (final entry in unsafe.entries) {
      test('rejects ${entry.key} at the union factory', () {
        expect(
          () => AppFailure.interrupted(
            message: 'x',
            partialOutput: <String, Object?>{'value': entry.value},
          ),
          throwsA(isA<ArgumentError>()),
        );
      });
    }

    test('rejects a non-String nested map key', () {
      expect(
        () => AppFailure.interrupted(
          message: 'x',
          partialOutput: <String, Object?>{
            'm': <Object, Object>{1: 'one'},
          },
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('names the offending path and runtime type', () {
      expect(
        () => AppFailure.interrupted(
          message: 'x',
          partialOutput: <String, Object?>{
            'user': <String, Object?>{'when': DateTime(2026)},
          },
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            allOf(contains('/partialOutput/user/when'), contains('DateTime')),
          ),
        ),
      );
    });

    test('accepts every JSON value kind', () {
      final failure = AppFailure.interrupted(
        message: 'x',
        partialOutput: <String, Object?>{
          'string': 's',
          'int': 1,
          'double': 2.5,
          'bool': true,
          'null': null,
          'list': <Object?>[1, 'a', false, null],
          'map': <String, Object?>{
            'nested': <Object?>[1.0],
          },
        },
      );

      expect(failure, isA<InterruptedFailure>());
      expect((failure as InterruptedFailure).partialOutput, hasLength(7));
    });

    test('accepts an absent partialOutput', () {
      expect(AppFailure.interrupted(message: 'x'), isA<InterruptedFailure>());
    });

    test('accepted partialOutput round-trips canonical JSON and the wire', () {
      final failure = AppFailure.interrupted(
        message: 'x',
        partialOutput: <String, Object?>{
          'a': 1,
          'b': <Object?>['x', null, 1.5],
        },
      );

      final wire = failure.toWire();
      expect(() => zfaCanonicalJson(wire), returnsNormally);
      expect(
        AppFailure.fromWire(Map<String, Object?>.of(wire)).getOrThrow(),
        failure,
      );
    });

    test('only InterruptedFailure carries an untyped Map on the wire', () {
      final variants = <AppFailure>[
        AppFailure.network(message: 'm'),
        AppFailure.rateLimit(message: 'm'),
        AppFailure.timeout(message: 'm'),
        AppFailure.boundaryViolation(
          message: 'm',
          violations: const <FieldViolation>[],
        ),
        AppFailure.cancelled(message: 'm'),
        AppFailure.interrupted(
          message: 'm',
          partialOutput: <String, Object?>{'k': 1},
        ),
        AppFailure.compositeAbort(
          message: 'm',
          failures: <AppFailure>[AppFailure.timeout(message: 't')],
          attemptedCompensations: 1,
        ),
        AppFailure.conflict(message: 'm'),
        AppFailure.notFound(message: 'm'),
        AppFailure.policyDenied(message: 'm'),
        AppFailure.unauthenticated(message: 'm'),
        AppFailure.storage(message: 'm'),
        AppFailure.unexpected(message: 'm'),
        AppFailure.syncCursorRejected(message: 'm'),
      ];

      final carriers = <String, List<String>>{};
      for (final variant in variants) {
        final maps = variant
            .toWire()
            .entries
            .where((entry) => entry.value is Map)
            .map((entry) => entry.key)
            .toList();
        if (maps.isNotEmpty) carriers[variant.runtimeType.toString()] = maps;
      }

      expect(carriers, <String, List<String>>{
        'InterruptedFailure': <String>['partialOutput'],
      });
    });
  });
}
