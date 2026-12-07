import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The shared ZFC-017 wire contract for one generated `@Zorphy*` record.
///
/// This is the interim form of the emitted `*_zorphy_contract_test.dart` that
/// `zorphy` will eventually generate from the archetype AST. It exists because
/// 163 of the kernel's mutation survivors live in generated parts: the mutants
/// are real (a rewritten wire key or a dropped field comparison is observable),
/// so they are killed here rather than excluded or hand-pinned per record.
///
/// The generated boundary is a **result**, not an exception: `fromWire` returns
/// `ZorphyBoundaryResult<T>` and never throws. A failure is a `BoundaryErr<T>`
/// whose `violations` name the offending JSON pointer, so every assertion below
/// checks `isOk` and the violating `path` — asserting `throwsA(...)` against this
/// API would not even compile.
///
/// Arguments:
///  * [sample] — a fully-populated instance;
///  * [clone] — a second instance built from fresh but equal collections, so a
///    shallow `==` (reference comparison on a `Map` field) fails here;
///  * [toWire]/[fromWire] — the record's own codec, passed by tear-off;
///  * [fieldMutations] — field-name to a value differing in only that field;
///  * [nullableWireKeys] — wire keys whose absence must decode, not violate;
///  * [resolvePath]/[pointerPaths] — the record's `resolvePath` tear-off and the
///    JSON pointers it must resolve, so the `arith.div` (`/` -> `\*`) rewrite of
///    a pointer key is observed rather than left as a survivor.

/// Assert every declared pointer resolves back to itself.
void expectZorphyWireContract<T extends Object>({
  required String debugName,
  required T sample,
  required T clone,
  required Map<String, Object?> Function(T value) toWire,
  required ZorphyBoundaryResult<T> Function(Map<String, Object?> wire) fromWire,
  required Map<String, T> fieldMutations,
  Set<String> nullableWireKeys = const <String>{},
  ZorphyLens<Object?, Object?>? Function(String pointer)? resolvePath,
  List<String> pointerPaths = const <String>[],
}) {
  final wire = toWire(sample);

  test('$debugName round-trips its wire form', () {
    final result = fromWire(Map<String, Object?>.of(wire));
    expect(result.isOk, isTrue, reason: 'the wire form must decode');
    expect(result.valueOrNull, equals(sample));
    expect(result.valueOrNull!.hashCode, equals(sample.hashCode));
  });

  test('$debugName compares structurally, not by identity', () {
    expect(clone, equals(sample));
    expect(sample, equals(clone));
    expect(clone.hashCode, equals(sample.hashCode));
    expect(sample, isNot(equals(Object())));
  });

  for (final key in wire.keys) {
    final isRequired = !nullableWireKeys.contains(key);

    test('$debugName rejects a wrong-typed "$key" at \$/$key', () {
      final bad = Map<String, Object?>.of(wire)..[key] = Object();
      final result = fromWire(bad);
      expect(result.isOk, isFalse, reason: 'Object() is not a valid "$key"');
      expect(
        (result as BoundaryErr<T>).violations.map((v) => v.path),
        contains('/$key'),
        reason: 'the violation must name the offending pointer',
      );
    });

    test(
      '$debugName ${isRequired ? 'requires' : 'tolerates a missing'} "$key"',
      () {
        final missing = Map<String, Object?>.of(wire)..remove(key);
        final result = fromWire(missing);
        if (isRequired) {
          expect(result.isOk, isFalse);
          expect(
            (result as BoundaryErr<T>).violations.map((v) => v.path),
            contains('/$key'),
          );
        } else {
          expect(result.isOk, isTrue, reason: '"$key" is nullable');
        }
      },
    );
  }

  for (final entry in fieldMutations.entries) {
    test('$debugName observes "${entry.key}" in == and hashCode', () {
      expect(
        entry.value,
        isNot(equals(sample)),
        reason: '"${entry.key}" is ignored by ==',
      );
      expect(
        sample,
        isNot(equals(entry.value)),
        reason: '== must be symmetric about "${entry.key}"',
      );
      expect(
        entry.value.hashCode,
        isNot(equals(sample.hashCode)),
        reason: '"${entry.key}" is ignored by hashCode',
      );
    });
  }

  if (resolvePath != null && pointerPaths.isNotEmpty) {
    test('$debugName resolves every declared JSON pointer', () {
      for (final pointer in pointerPaths) {
        final lens = resolvePath(pointer);
        expect(
          lens,
          isNotNull,
          reason:
              'resolvePath("$pointer") returned null — its wire key drifted',
        );
        expect(
          lens!.path,
          pointer,
          reason: 'the lens must report the pointer it resolves by',
        );
      }
      expect(
        resolvePath('/notAField'),
        isNull,
        reason: 'an undeclared pointer must not resolve',
      );
    });
  }

  test('$debugName names every field in toString', () {
    final rendered = sample.toString();
    for (final key in wire.keys) {
      expect(rendered, contains(key), reason: 'toString omits "$key"');
    }
  });
}
