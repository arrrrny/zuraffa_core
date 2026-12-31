// No-domain-noun gate for public Layer 1 declarations (ZFC-024, issue #81).
//
// "What belongs in the core" stops being a judgement call: a public type whose
// name carries a domain noun (`Product`, `Order`, `Listing`) is a domain model,
// not a kernel primitive, and does not belong in Layer 1. This gate fails
// closed on any such type declaration under `lib/`.
//
// Parsing is AST-level through `package:analyzer` (a dev dependency, so the
// runtime dependency floor in dependency_boundary_test.dart is untouched) so
// the gate reads real declarations rather than regexing declaration text: a
// class named after a noun behind any modifier combination, an `extension` or
// `typedef` or `mixin` named after a noun, or a decorated declaration is
// caught, while a noun inside a comment or a string literal is not a
// declaration and does not trip the gate.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// The domain nouns that must never appear in a Layer 1 type name.
const List<String> domainNouns = <String>['Product', 'Order', 'Listing'];

/// Every node in [root]'s subtree, [root] included.
Iterable<AstNode> walk(AstNode root) sync* {
  yield root;
  for (final child in root.childEntities) {
    if (child is AstNode) yield* walk(child);
  }
}

/// The declared type name on a type-declaration node, or `null` when the node
/// is not a class/enum/mixin/extension/typedef.
String? typeDeclarationName(AstNode node) => switch (node) {
  ClassDeclaration c => c.namePart.typeName.lexeme,
  EnumDeclaration e => e.namePart.typeName.lexeme,
  MixinDeclaration m => m.name.lexeme,
  ExtensionDeclaration x => x.name?.lexeme,
  TypeAlias t => t.name.lexeme,
  _ => null,
};

/// The 1-based line of [offset] in [source].
int lineOf(String source, int offset) {
  var line = 1;
  for (var i = 0; i < offset && i < source.length; i++) {
    if (source.codeUnitAt(i) == 0x0A) line++;
  }
  return line;
}

/// A declaration name carrying a domain noun, as `path:line: name`.
///
/// Only real type declarations are considered — comments and string literals
/// are not AST declarations and are never flagged.
List<String> domainNounViolations(Map<String, String> sources) {
  final violations = <String>[];
  for (final entry in sources.entries) {
    for (final node in walk(parseString(content: entry.value).unit)) {
      final name = typeDeclarationName(node);
      if (name == null) continue;
      for (final noun in domainNouns) {
        if (name.contains(noun)) {
          violations.add(
            '${entry.key}:${lineOf(entry.value, node.offset)}: '
            'domain noun "$noun" in $name',
          );
          break;
        }
      }
    }
  }
  return violations;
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

      // Bypass probes: shapes a text/regex gate could miss or over-match.
      test('a domain noun inside a string literal is NOT flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart':
              "final s = 'class Product {}';\nclass ZfaCounter {}\n",
        });
        expect(violations, isEmpty);
      });

      test('an extension named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart': 'extension Order on Object {}\n',
        });
        expect(violations, hasLength(1));
      });

      test('a typedef named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart': 'typedef Listing = int;\n',
        });
        expect(violations, hasLength(1));
      });

      test('a mixin named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart': 'mixin Product on Object {}\n',
        });
        expect(violations, hasLength(1));
      });

      test('a decorated class named after a domain noun is flagged', () {
        final violations = domainNounViolations({
          'lib/src/runtime/x.dart':
              '@pragma("vm:entry-point")\nfinal class Product {}\n',
        });
        expect(violations, hasLength(1));
      });
    });
  });
}
