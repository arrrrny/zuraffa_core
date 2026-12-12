// The runtime JSON-value guard and the durable canonical encoder must accept
// the same value space (zuraffa_core#292).
//
// `zfaIsJsonValue` lives in the runtime tier (the failure vocabulary needs it
// at construction) and `zfaCanonicalJson` in the durable tier (it defines the
// persisted identities). The effect-domain boundary is one-directional, so the
// runtime guard cannot call the encoder; this durable-side agreement test is
// what keeps the two definitions from drifting: every value the guard accepts
// MUST be encodable by the canonical encoder.

import 'package:test/test.dart';
import 'package:zuraffa_core/src/runtime/failure/json_safety.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Values the guard accepts, covering every JSON value kind and its nesting.
const List<Object?> accepted = <Object?>[
  null,
  true,
  false,
  0,
  -1,
  1.5,
  -0.0,
  '',
  'text with "quotes" and \\ escapes',
  <Object?>[],
  <Object?>[1, 'two', true, null, 2.5],
  <String, Object?>{},
  <String, Object?>{
    'a': 1,
    'b': <Object?>[null],
  },
  <String, Object?>{
    'outer': <String, Object?>{
      'inner': <Object?>[
        <String, Object?>{'deep': 3.25},
      ],
    },
  },
];

/// Values the guard rejects and the canonical encoder also cannot persist.
final List<Object?> rejected = <Object?>[
  Uri.parse('https://example.test/x'),
  DateTime(2026),
  <Object?>{1, 2},
  double.nan,
  double.infinity,
  double.negativeInfinity,
  Exception('boom'),
  <String, Object?>{'nested': Uri.parse('x://y')},
  <String, Object?>{
    'list': <Object?>[1, DateTime(2026)],
  },
];

void main() {
  group('the JSON guard agrees with the canonical encoder', () {
    test('every accepted value is canonical-encodable', () {
      for (final value in accepted) {
        expect(zfaIsJsonValue(value), isTrue, reason: '$value');
        expect(
          () => zfaCanonicalJson(value),
          returnsNormally,
          reason: '$value',
        );
      }
    });

    test('every rejected value is also rejected by the encoder', () {
      for (final value in rejected) {
        expect(zfaIsJsonValue(value), isFalse, reason: '$value');
        expect(
          () => zfaCanonicalJson(value),
          throwsA(anything),
          reason: '$value',
        );
      }
    });

    test('the guard is stricter than the encoder on non-String map keys', () {
      // The encoder stringifies a key, so it succeeds; the guard refuses it
      // because the stringified key cannot decode back to the original key.
      const value = <Object, Object>{1: 'one'};
      expect(zfaIsJsonValue(value), isFalse);
      expect(() => zfaCanonicalJson(value), returnsNormally);
    });

    test(
      'zfaCheckJsonValue throws an ArgumentError only for rejected values',
      () {
        for (final value in accepted) {
          expect(
            () => zfaCheckJsonValue(value),
            returnsNormally,
            reason: '$value',
          );
        }
        for (final value in rejected) {
          expect(
            () => zfaCheckJsonValue(value, path: '/partialOutput'),
            throwsA(
              isA<ArgumentError>().having(
                (error) => error.invalidValue.toString(),
                'invalidValue',
                value.toString(),
              ),
            ),
            reason: '$value',
          );
        }
      },
    );
  });
}
