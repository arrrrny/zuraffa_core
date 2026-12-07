import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Value-mutation supplement for `CompositeAbortFailure.failures`.
///
/// `failures` is `List<AppFailure>` — the generated union class — and while a
/// library's `.zorphy.dart` part is being built that reference resolves to
/// `InvalidType`, whose name is gone from the type. The contract emitter cannot
/// recover it without reading source, so this variant's contract suite carries
/// only its pointer and wire-rejection rows. The field is declared through
/// `type_overrides`, and what that still cannot synthesise — a non-empty list of
/// *distinct, deep-equal* child failures — is pinned here.
///
/// The list is what a shallow `==`/`hashCode` mutant survives on: identity
/// comparison of the outer list, or of the children inside it, passes the
/// generated suite's single-element checks but breaks on these.
void main() {
  const message = 'composite operation aborted';

  CompositeAbortFailure build({
    List<AppFailure>? failures,
    int attemptedCompensations = 2,
    String? traceId,
  }) => CompositeAbortFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: false,
    failures: failures ?? _sampleFailures(),
    attemptedCompensations: attemptedCompensations,
  );

  group('CompositeAbortFailure.failures deep equality', () {
    test('distinct lists of distinct but equal children compare equal', () {
      final left = build();
      final right = build();

      // Guard the premise: different list instances, different children.
      expect(identical(left.failures, right.failures), isFalse);
      expect(identical(left.failures.first, right.failures.first), isFalse);

      expect(left == right, isTrue);
      expect(right == left, isTrue);
      expect(left != right, isFalse);
      expect(left.hashCode, equals(right.hashCode));
    });

    test('equality survives a copied list and re-ordered construction', () {
      final base = build();

      // `fromTrusted` copies the list, so the caller's list identity cannot be
      // what equality depends on.
      final fromCopy = CompositeAbortFailure.fromTrusted(
        message: message,
        isRetryable: false,
        failures: List<AppFailure>.of(base.failures),
        attemptedCompensations: 2,
      );

      expect(fromCopy == base, isTrue);
      expect(fromCopy.hashCode, equals(base.hashCode));
    });
  });

  group('CompositeAbortFailure.failures separates value, order and length', () {
    test('one changed element value separates == and hashCode, both ways', () {
      final base = build();
      final changed = build(
        failures: <AppFailure>[
          const NotFoundFailure.fromTrusted(
            message: 'record missing',
            isRetryable: false,
          ),
          const NetworkFailure.fromTrusted(
            message: 'upstream 503 CHANGED',
            isRetryable: true,
          ),
        ],
      );

      expect(base == changed, isFalse);
      expect(changed == base, isFalse);
      expect(base != changed, isTrue);
      expect(changed != base, isTrue);
      expect(base.hashCode, isNot(equals(changed.hashCode)));
      // Siblings identical, so only the element value can explain it.
      expect(base.attemptedCompensations, changed.attemptedCompensations);
      expect(base.message, changed.message);
    });

    test('reordered elements separate == and hashCode', () {
      final base = build();
      final reordered = build(
        failures: <AppFailure>[
          const NetworkFailure.fromTrusted(
            message: 'upstream 503',
            isRetryable: true,
          ),
          const NotFoundFailure.fromTrusted(
            message: 'record missing',
            isRetryable: false,
          ),
        ],
      );

      expect(base.failures.length, reordered.failures.length);
      expect(base == reordered, isFalse);
      expect(base.hashCode, isNot(equals(reordered.hashCode)));
    });

    test('a truncated or empty list separates == and hashCode', () {
      final base = build();
      final truncated = build(failures: <AppFailure>[base.failures.first]);
      final empty = build(failures: const <AppFailure>[]);

      for (final mutated in <CompositeAbortFailure>[truncated, empty]) {
        expect(base == mutated, isFalse);
        expect(mutated == base, isFalse);
        expect(base.hashCode, isNot(equals(mutated.hashCode)));
      }
      // Two empties are equal: the absence is a value, not a hole.
      expect(empty == build(failures: const <AppFailure>[]), isTrue);
    });
  });

  group('CompositeAbortFailure.copyWith isolation', () {
    test('copyWith() reproduces the value', () {
      final base = build();
      final copy = base.copyWith();

      expect(identical(copy, base), isFalse);
      expect(copy, equals(base));
      expect(copy.hashCode, equals(base.hashCode));
    });

    test('copyWith(failures:) replaces only that field', () {
      final base = build(traceId: 'trace-1');
      final replacement = <AppFailure>[
        ...base.failures,
        const CancelledFailure.fromTrusted(
          message: 'operator cancelled',
          isRetryable: false,
        ),
      ];
      final updated = base.copyWith(failures: replacement);

      expect(updated.failures, equals(replacement));
      expect(updated.message, equals(base.message));
      expect(updated.traceId, equals('trace-1'));
      expect(updated.attemptedCompensations, base.attemptedCompensations);
      expect(updated == base, isFalse);
      expect(base == updated, isFalse);
      expect(updated.hashCode, isNot(equals(base.hashCode)));
    });

    test('copyWith(attemptedCompensations:) replaces only that field', () {
      final base = build();
      final updated = base.copyWith(attemptedCompensations: 9);

      expect(updated.attemptedCompensations, 9);
      expect(updated.failures, equals(base.failures));
      expect(updated == base, isFalse);
      expect(updated.hashCode, isNot(equals(base.hashCode)));
    });
  });

  group('CompositeAbortFailure.failures wire round trip', () {
    test('the list encodes as a list of kind-tagged child maps', () {
      final wire = build().toWire();
      final encoded = wire['failures'];

      expect(encoded, isA<List<Object?>>());
      final children = encoded! as List<Object?>;
      expect(children, hasLength(2));
      expect(children.first, isA<Map<String, Object?>>());
      expect(
        (children.first! as Map<String, Object?>)['kind'],
        equals('not_found_failure'),
      );
    });

    test('decodes back to an equal value via the leaf and via the union', () {
      final base = build();

      final leaf = CompositeAbortFailure.fromWire(
        Map<String, Object?>.of(base.toWire()),
      );
      expect(leaf.isOk, isTrue);
      expect(leaf.getOrThrow(), equals(base));
      expect(leaf.getOrThrow().hashCode, equals(base.hashCode));

      // The union dispatch must land on the same variant: this is the
      // `kind`-discriminated path a discriminator mutant breaks.
      final union = AppFailure.fromWire(Map<String, Object?>.of(base.toWire()));
      expect(union.isOk, isTrue);
      expect(union.getOrThrow(), isA<CompositeAbortFailure>());
      expect(union.getOrThrow(), equals(base));
    });

    test('a corrupt child element is a BoundaryErr, never a throw', () {
      final wire = Map<String, Object?>.of(build().toWire());

      // 1. A non-map element where a failure envelope is expected.
      wire['failures'] = <Object?>[42];
      final nonMap = CompositeAbortFailure.fromWire(wire);
      expect(nonMap.isOk, isFalse);
      expect(nonMap, isA<BoundaryErr<CompositeAbortFailure>>());
      expect(() => nonMap.getOrThrow(), throwsStateError);

      // 2. An unknown child discriminator inside the union dispatch.
      wire['failures'] = <Object?>[
        <String, Object?>{'kind': '__unknown_child_failure__'},
      ];
      final unknownChild = AppFailure.fromWire(wire);
      expect(unknownChild.isOk, isFalse);
      expect(unknownChild, isA<BoundaryErr<AppFailure>>());
      expect(() => unknownChild.getOrThrow(), throwsStateError);
    });
  });
}

/// Deliberately NOT `const`: a const constructor invocation is canonicalized, so
/// two builds would share one child instance and the "distinct children" premise
/// (and the shallow-`==` mutant it catches) would be untestable.
List<AppFailure> _sampleFailures() => <AppFailure>[
  NotFoundFailure.fromTrusted(message: 'record missing', isRetryable: false),
  NetworkFailure.fromTrusted(message: 'upstream 503', isRetryable: true),
];
