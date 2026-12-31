import 'package:test/test.dart';
import 'package:zuraffa_core/src/runtime/failure/json_safety.dart';

void main() {
  group('pointer paths are RFC 6901', () {
    test('escapes ~ and / in map keys', () {
      final violation = zfaJsonValueViolation(<String, Object?>{
        'a/b': <String, Object?>{'c~d': DateTime(2026)},
      }, path: '/partialOutput');

      expect(violation, isNotNull);
      expect(violation!.path, '/partialOutput/a~1b/c~0d');
      expect(violation.reason, contains('DateTime'));
    });

    test('reports list indices as segments', () {
      final violation = zfaJsonValueViolation(<Object?>[
        1,
        <Object?>[2, Uri.parse('x://y')],
      ], path: '/partialOutput');

      expect(violation, isNotNull);
      expect(violation!.path, '/partialOutput/1/1');
      expect(violation.reason, contains('Uri'));
    });

    test('the root of an implicit path is /', () {
      final violation = zfaJsonValueViolation(DateTime(2026));

      expect(violation, isNotNull);
      expect(violation!.path, '/');
    });

    test('zfaIsJsonValue reports a root violation at /', () {
      expect(zfaIsJsonValue(DateTime(2026)), isFalse);
      expect(zfaIsJsonValue(<Object?>[DateTime(2026)]), isFalse);
    });

    test('a non-finite number names itself as non-finite', () {
      final violation = zfaJsonValueViolation(double.nan);

      expect(violation, isNotNull);
      expect(violation!.reason, contains('non-finite'));
    });
  });

  group('edge values', () {
    test('null is a JSON value', () {
      expect(zfaIsJsonValue(null), isTrue);
      expect(zfaJsonValueViolation(null), isNull);
    });
  });

  group('cycle guard', () {
    test('rejects a self-referential list instead of overflowing', () {
      final list = <Object?>[];
      list.add(list);

      expect(zfaIsJsonValue(list), isFalse);
      expect(
        () => zfaCheckJsonValue(list),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('cyclic'),
          ),
        ),
      );
    });

    test('rejects a self-referential map', () {
      final map = <String, Object?>{};
      map['self'] = map;

      expect(zfaIsJsonValue(map), isFalse);
      expect(() => zfaCheckJsonValue(map), throwsA(isA<ArgumentError>()));
    });

    test('accepts a shared but acyclic substructure', () {
      final shared = <Object?>[1, 2];

      expect(zfaIsJsonValue(<Object?>[shared, shared]), isTrue);
    });

    test('accepts a shared but acyclic map', () {
      final shared = <String, Object?>{'a': 1};

      expect(zfaIsJsonValue(<Object?>[shared, shared]), isTrue);
    });
  });

  group('depth guard', () {
    Object? nested(int levels) {
      Object? value = 'leaf';
      for (var i = 0; i < levels; i++) {
        value = <Object?>[value];
      }
      return value;
    }

    test('accepts 64 container levels', () {
      expect(zfaIsJsonValue(nested(64)), isTrue);
    });

    test('rejects 65 container levels instead of overflowing', () {
      expect(zfaIsJsonValue(nested(65)), isFalse);
      expect(
        () => zfaCheckJsonValue(nested(65)),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('nesting'),
          ),
        ),
      );
    });

    Object? nestedMap(int levels) {
      Object? value = 'leaf';
      for (var i = 0; i < levels; i++) {
        value = <String, Object?>{'k': value};
      }
      return value;
    }

    test('accepts and rejects nested maps at the same bound', () {
      expect(zfaIsJsonValue(nestedMap(64)), isTrue);
      expect(zfaIsJsonValue(nestedMap(65)), isFalse);
    });
  });

  group('default-root pointers are single-slash', () {
    test('the default root does not double the slash on a list child', () {
      final violation = zfaJsonValueViolation(<Object?>[DateTime(2026)]);

      expect(violation, isNotNull);
      expect(violation!.path, '/0', reason: 'not //0');
      expect(violation.reason, contains('DateTime'));
    });

    test('the default root does not double the slash on a map key', () {
      final violation = zfaJsonValueViolation(<String, Object?>{
        'a/b': DateTime(2026),
      });

      expect(violation, isNotNull);
      expect(violation!.path, '/a~1b', reason: 'not //a~1b');
    });

    test('a nested default-root path stays single-slash at every level', () {
      final violation = zfaJsonValueViolation(<Object?>[
        <String, Object?>{'k': DateTime(2026)},
      ]);

      expect(violation, isNotNull);
      expect(violation!.path, '/0/k', reason: 'not //0/k or ///k');
    });
  });
}
