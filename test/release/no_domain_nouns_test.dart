// No-domain-noun gate for public Layer 1 declarations (ZFC-024, issue #81).
//
// "What belongs in the core" stops being a judgement call: a public type whose
// name carries a domain noun (`Product`, `Order`, `Listing`) is a domain model,
// not a kernel primitive, and does not belong in Layer 1. This gate fails
// closed on any such type declaration under `lib/`.
//
// A declaration is a `class` / `enum` / `mixin` / `extension` / `typedef`
// whose declared NAME contains a domain noun. Comments are stripped first, so
// a doc-comment example (`/// store.query(Product.descriptor)`) is not a
// declaration and does not trip the gate — only a real type named after a
// domain noun does.
//
// Parsing is source-level and dependency-free by necessity (AGENTS.md rule 1
// forbids `package:analyzer`; see `dependency_boundary_test.dart`).

import 'dart:io';

import 'package:test/test.dart';

/// The domain nouns that must never appear in a Layer 1 type name.
const List<String> domainNouns = <String>['Product', 'Order', 'Listing'];

/// A declaration name carrying a domain noun, as `path:line: name`.
List<String> domainNounViolations(Map<String, String> sources) {
  final violations = <String>[];
  for (final entry in sources.entries) {
    final stripped = _stripComments(entry.value);
    final lines = stripped.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final name = _declaredTypeName(lines[i]);
      if (name == null) continue;
      for (final noun in domainNouns) {
        if (name.contains(noun)) {
          violations.add('${entry.key}:${i + 1}: domain noun "$noun" in $name');
          break;
        }
      }
    }
  }
  return violations;
}

/// The declared type name on a declaration line, or `null`.
String? _declaredTypeName(String line) {
  final match = RegExp(
    r'^\s*(?:(?:abstract|base|final|sealed|interface)\s+)*(?:class|enum|mixin|extension|typedef)\s+([A-Za-z_][A-Za-z0-9_]*)',
  ).firstMatch(line);
  return match?.group(1);
}

/// [source] with `//` line comments and `/* */` block comments removed.
String _stripComments(String source) {
  final noBlock = source.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
  return noBlock
      .split('\n')
      .map((line) {
        final idx = line.indexOf('//');
        return idx < 0 ? line : line.substring(0, idx);
      })
      .join('\n');
}

Map<String, String> _libSources() => {
  for (final entity in Directory('lib').listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      entity.path.replaceAll(r'\', '/'): entity.readAsStringSync(),
};

void main() {
  group('no domain nouns in Layer 1 (ZFC-024, issue #81)', () {
    test('no public Layer 1 declaration is named after a domain noun', () {
      expect(
        domainNounViolations(_libSources()),
        isEmpty,
        reason:
            'a type carrying Product/Order/Listing is a domain model, not a '
            'kernel primitive — it does not belong in the core',
      );
    });

    group('the gate is not vacuous', () {
      test('a class named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart': 'final class Product {}\n',
        });
        expect(violations, hasLength(1));
        expect(violations.single, contains('Product'));
      });

      test('a domain noun in a doc comment is NOT flagged', () {
        final violations = domainNounViolations({
          'lib/src/durable/store/zfa_query.dart':
              '/// store.query(Product.descriptor)\nclass ZfaQuery<T> {}\n',
        });
        expect(violations, isEmpty);
      });

      test(
        'a lowercase identifier that merely contains a noun is NOT flagged',
        () {
          final violations = domainNounViolations({
            'lib/src/runtime/x.dart':
                'final orderCount = 0;\nclass ZfaCounter {}\n',
          });
          expect(violations, isEmpty);
        },
      );

      test('an enum named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart': 'enum Listing { a, b }\n',
        });
        expect(violations, hasLength(1));
      });
    });
  });
}
