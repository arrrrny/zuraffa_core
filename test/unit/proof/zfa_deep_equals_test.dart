import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/src/runtime/proof/zfa_deep_equals.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../support/zorphy_polymorphic_doubles.dart';

/// A minimal entity + patch double so the three-way merge can be exercised
/// with a wire value that is an `int` on one side and a `double` on the other,
/// without a codegen step.
final class NumDoc
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<String> {
  const NumDoc({required this.id, required this.n});

  final String id;
  final Object? n;

  @override
  bool operator ==(Object other) =>
      other is NumDoc && other.id == id && other.n == n;

  @override
  int get hashCode => Object.hash(id, n);
}

final class NumPatch implements ZorphyPatch<NumDoc> {
  const NumPatch(this.value);

  final Object? value;

  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Set<String> get changedPaths => const {'/n'};

  @override
  NumDoc apply(NumDoc target) => target;

  @override
  ZorphyPatch<NumDoc> compose(covariant ZorphyPatch<NumDoc> next) => next;

  @override
  ZorphyPatch<NumDoc> invert(NumDoc before) => this;

  @override
  Map<String, Object?> toWire() => <String, Object?>{'n': value};
}

void main() {
  group('zfaDeepEquals cycle guard', () {
    test(
      'mutually cyclic identical maps compare true without StackOverflowError',
      () {
        final a = <String, Object?>{};
        a['self'] = a;
        final b = <String, Object?>{};
        b['self'] = b;
        expect(zfaDeepEquals(a, b), isTrue);
      },
    );

    test(
      'mutually cyclic identical lists compare true without StackOverflowError',
      () {
        final a = <Object?>[];
        a.add(a);
        final b = <Object?>[];
        b.add(b);
        expect(zfaDeepEquals(a, b), isTrue);
      },
    );

    test('structurally differing cyclic maps return false', () {
      final a = <String, Object?>{'x': 1};
      a['self'] = a;
      final b = <String, Object?>{'x': 2};
      b['self'] = b;
      expect(zfaDeepEquals(a, b), isFalse);
    });

    test('structurally differing cyclic lists return false', () {
      final a = <Object?>[1];
      a.add(a);
      final b = <Object?>[2];
      b.add(b);
      expect(zfaDeepEquals(a, b), isFalse);
    });

    test(
      'a cycle that closes on a structurally equal sub-tree still returns true',
      () {
        final leftA = <String, Object?>{};
        final rightA = <String, Object?>{};
        final a = <String, Object?>{'left': leftA, 'right': rightA};
        leftA['loop'] = a;
        rightA['loop'] = a;
        final leftB = <String, Object?>{};
        final rightB = <String, Object?>{};
        final b = <String, Object?>{'left': leftB, 'right': rightB};
        leftB['loop'] = b;
        rightB['loop'] = b;
        expect(zfaDeepEquals(a, b), isTrue);
      },
    );
  });

  group('zfaDeepEquals numeric kind', () {
    test('int 1 is not equal to double 1.0', () {
      expect(zfaDeepEquals(1, 1.0), isFalse);
    });

    test('int 1 equals int 1', () {
      expect(zfaDeepEquals(1, 1), isTrue);
    });

    test('double 1.0 equals double 1.0', () {
      expect(zfaDeepEquals(1.0, 1.0), isTrue);
    });

    test('NaN equals NaN', () {
      expect(zfaDeepEquals(double.nan, double.nan), isTrue);
    });

    test('nested int/double divergence is caught inside a map', () {
      expect(
        zfaDeepEquals(<String, Object?>{'n': 1}, <String, Object?>{'n': 1.0}),
        isFalse,
      );
    });

    test('nested int/double divergence is caught inside a list', () {
      expect(zfaDeepEquals(<Object?>[1, 2], <Object?>[1.0, 2]), isFalse);
    });

    test('matching numeric kinds nested in collections still compare true', () {
      expect(
        zfaDeepEquals(
          <String, Object?>{'n': 1, 'd': 2.5},
          <String, Object?>{'n': 1, 'd': 2.5},
        ),
        isTrue,
      );
    });
  });

  group('zfaMergeThreeWay', () {
    test('treats 1 and 1.0 as divergent wire values, not convergent', () {
      final merged = zfaMergeThreeWay<NumDoc>(
        local: const NumPatch(1),
        remote: const NumPatch(1.0),
      );
      final failure = merged.fold<ConflictFailure>(
        (p) => fail('expected Err, got Ok($p)'),
        (f) => f,
      );
      expect(failure, isA<ConflictFailure>());
      expect(failure.message, contains('/n'));
    });

    test('still treats two equal ints as convergent', () {
      final merged = zfaMergeThreeWay<NumDoc>(
        local: const NumPatch(1),
        remote: const NumPatch(1),
      );
      expect(merged.isOk, isTrue);
      expect(merged.valueOrNull, isNotNull);
    });

    test('still treats two equal doubles as convergent', () {
      final merged = zfaMergeThreeWay<NumDoc>(
        local: const NumPatch(1.0),
        remote: const NumPatch(1.0),
      );
      expect(merged.isOk, isTrue);
      expect(merged.valueOrNull, isNotNull);
    });
  });
}
