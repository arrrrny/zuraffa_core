import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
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

    // The hand-written spec factory carries the same guard as the generated
    // concrete `AppFailure.interrupted`, and every other test reaches the
    // generated one. Without this the spec factory's `'/partialOutput'` path is
    // unobserved and a `/` -> `*` mutant there survives the gate.
    test(
      'the hand-written \$AppFailure.interrupted spec factory names the path',
      () {
        expect(
          () => $AppFailure.interrupted(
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
      },
    );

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

  group('appFailureFromWireChecked', () {
    Map<String, Object?> unsafeInterruptedWire() =>
        AppFailure.interrupted(
            message: 'x',
            partialOutput: <String, Object?>{'ok': 1},
          ).toWire()
          ..['partialOutput'] = <String, Object?>{
            'user': <String, Object?>{'when': DateTime(2026)},
          };

    test('AppFailure.fromWire alone still accepts an unsafe partialOutput', () {
      final decoded = AppFailure.fromWire(unsafeInterruptedWire());

      expect(decoded, isA<BoundaryOk<AppFailure>>());
      expect(
        () => zfaCanonicalJson(decoded.getOrThrow().toWire()),
        throwsA(anything),
      );
    });

    test('reports the offending pointer as a FieldViolation', () {
      final decoded = appFailureFromWireChecked(unsafeInterruptedWire());

      expect(decoded, isA<BoundaryErr<AppFailure>>());
      final violation = (decoded as BoundaryErr<AppFailure>).violations.single;
      expect(violation.path, '/partialOutput/user/when');
      expect(violation.actual, contains('DateTime'));
    });

    test('a valid wire decodes unchanged', () {
      final failure = AppFailure.interrupted(
        message: 'x',
        partialOutput: <String, Object?>{'a': 1},
      );

      expect(
        appFailureFromWireChecked(failure.toWire()),
        BoundaryOk<AppFailure>(failure),
      );
    });

    test('a failure without a partialOutput passes through', () {
      final failure = AppFailure.interrupted(message: 'x');

      expect(
        appFailureFromWireChecked(failure.toWire()),
        BoundaryOk<AppFailure>(failure),
      );
    });

    test('a non-carrier variant passes through', () {
      final failure = AppFailure.network(message: 'n');

      expect(
        appFailureFromWireChecked(failure.toWire()),
        BoundaryOk<AppFailure>(failure),
      );
    });

    test('a composite whose children are all safe passes through', () {
      final failure = AppFailure.compositeAbort(
        message: 'outer',
        failures: <AppFailure>[
          AppFailure.interrupted(
            message: 'inner',
            partialOutput: <String, Object?>{'a': 1},
          ),
        ],
        attemptedCompensations: 1,
      );

      expect(
        appFailureFromWireChecked(failure.toWire()),
        BoundaryOk<AppFailure>(failure),
      );
    });

    test('an undecodable wire stays a BoundaryErr', () {
      expect(
        appFailureFromWireChecked(<String, Object?>{'kind': 'nope'}),
        isA<BoundaryErr<AppFailure>>(),
      );
    });

    test('checks an InterruptedFailure nested in a CompositeAbortFailure', () {
      final wire = AppFailure.compositeAbort(
        message: 'outer',
        failures: <AppFailure>[
          AppFailure.interrupted(
            message: 'inner',
            partialOutput: <String, Object?>{'ok': 1},
          ),
        ],
        attemptedCompensations: 1,
      ).toWire();
      final inner =
          (wire['failures']! as List<Object?>)[0] as Map<String, Object?>;
      inner['partialOutput'] = <String, Object?>{'bad': double.nan};

      final decoded = appFailureFromWireChecked(wire);

      expect(decoded, isA<BoundaryErr<AppFailure>>());
      expect(
        (decoded as BoundaryErr<AppFailure>).violations.single.path,
        '/failures/0/partialOutput/bad',
      );
    });
  });
}
