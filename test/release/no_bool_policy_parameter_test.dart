// No-`bool`-policy gate for the bootstrap path (ZFC-D1, #154).
//
// The composition root is a service like any other, and AGENTS.md / ZFA007
// forbid behavioural `bool` parameters on services. The two decisions the
// generated `ZuraffaBootstrap.run` used to take as flags —
// `eagerSingletons: bool` and `recoverOnStartup: bool` — are now sealed policy
// unions (`ZfaSingletonPolicy` / `ZfaRecoveryPolicy`), and the WAL supervisor
// derives replay safety from the intent archetype instead of taking a
// `replaySafe: bool`.
//
// This gate fails closed on a regression: a `bool` field on the bootstrap
// descriptor, or a `bool` parameter on `ZfaSupervisor.registerUseCase` /
// `ZfaWalJournal.appendIntent`, is exactly the drift the fleet rule stops.
//
// Parsing is source-level through `package:analyzer` (a dev dependency, so the
// runtime dependency floor in `dependency_boundary_test.dart` is untouched) so
// the check sees the real AST instead of a regex over the whole file that a
// far-away declaration could satisfy.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// Every node in [root]'s subtree, [root] included.
Iterable<AstNode> walk(AstNode root) sync* {
  yield root;
  for (final child in root.childEntities) {
    if (child is AstNode) yield* walk(child);
  }
}

/// The source text of the `class [className]` declaration in [source], or
/// `null` when the class is absent.
String? classSource(String source, String className) {
  for (final node in walk(parseString(content: source).unit)) {
    if (node is ClassDeclaration &&
        node.namePart.typeName.lexeme == className) {
      return node.toSource();
    }
  }
  return null;
}

/// The source text of every declaration named [memberName] in [source].
List<String> memberSources(String source, String memberName) {
  final found = <String>[];
  for (final node in walk(parseString(content: source).unit)) {
    if (node is MethodDeclaration && node.name.lexeme == memberName) {
      found.add(node.toSource());
    }
  }
  return found;
}

/// The `bool` field declarations a class body carries, as their names.
///
/// The declaration text comes from `AstNode.toSource()`, which serializes a
/// class body onto one line — hence the `{`/`;`/whitespace prefix instead of a
/// line anchor.
List<String> boolFields(String classSource) => RegExp(
  r'(?:^|[{;\s])(?:static\s+)?(?:final\s+|const\s+|late\s+)*bool\s+([A-Za-z_]\w*)\s*;',
  multiLine: true,
).allMatches(classSource).map((m) => m.group(1)!).toList();

/// The `bool` parameters a method declaration carries, as their names.
List<String> boolParameters(String methodSource) => RegExp(
  r'(?:^|[(,;{\s])bool\s+([A-Za-z_]\w*)',
  multiLine: true,
).allMatches(methodSource).map((m) => m.group(1)!).toList();

void main() {
  final specSource = File('lib/src/runtime/spec/zfa_layer_spec.dart')
      .readAsStringSync();
  final supervisorSource = File(
    'lib/src/durable/supervisor/zfa_supervisor.dart',
  ).readAsStringSync();
  final journalSource = File('lib/src/durable/wal/zfa_wal_journal.dart')
      .readAsStringSync();

  group('no `bool` policy parameter on the bootstrap path (#154)', () {
    test('ZfaDiBootstrapDescriptor carries policies, not flags', () {
      final descriptor = classSource(specSource, r'$ZfaDiBootstrapDescriptor');
      expect(
        descriptor,
        isNotNull,
        reason: 'the descriptor must be found for this gate to mean anything',
      );
      expect(boolFields(descriptor!), isEmpty);
      expect(descriptor, contains('ZfaSingletonPolicy singletonPolicy;'));
      expect(descriptor, contains('ZfaRecoveryPolicy recoveryPolicy;'));
      // The two flags this replaced stay gone.
      expect(descriptor, isNot(contains('eagerSingletons')));
      expect(descriptor, isNot(contains('recoverOnStartup: bool')));
    });

    test('ZfaSingletonPolicy and ZfaRecoveryPolicy exist, generated as sealed '
        'unions', () {
      final generated = File('lib/src/runtime/spec/zfa_layer_spec.zorphy.dart')
          .readAsStringSync();
      expect(generated, contains('sealed class ZfaSingletonPolicy'));
      expect(generated, contains('sealed class ZfaRecoveryPolicy'));
      expect(generated, contains('class EagerSingletonPolicy'));
      expect(generated, contains('class LazySingletonPolicy'));
      expect(generated, contains('class RecoverOnStartupPolicy'));
      expect(generated, contains('class DeferRecoveryPolicy'));
    });

    test('ZfaSupervisor.registerUseCase takes no `replaySafe: bool`', () {
      final methods = memberSources(supervisorSource, 'registerUseCase');
      final declaration = methods.firstWhere(
        (m) => m.contains('void registerUseCase'),
        orElse: () => '',
      );
      expect(
        declaration,
        isNotEmpty,
        reason: 'the method must be found for this gate to mean anything',
      );
      expect(boolParameters(declaration), isEmpty);
      expect(declaration, isNot(contains('replaySafe')));
    });

    test('ZfaWalJournal.appendIntent takes no `replaySafe: bool`', () {
      final methods = memberSources(journalSource, 'appendIntent');
      expect(methods, isNotEmpty);
      for (final method in methods) {
        expect(boolParameters(method), isEmpty);
        expect(method, isNot(contains('bool replaySafe')));
      }
    });

    group('the gate is not vacuous', () {
      test('a bool field on the descriptor is flagged', () {
        final flagged = classSource(
          'class \$ZfaDiBootstrapDescriptor {\n'
              '  final String entrypoint;\n'
              '  final bool eagerSingletons;\n'
              '}',
          r'$ZfaDiBootstrapDescriptor',
        );
        expect(boolFields(flagged!), <String>['eagerSingletons']);
      });

      test('a bool parameter on registerUseCase is flagged', () {
        final flagged = memberSources(
          'class ZfaSupervisor {\n'
              '  void registerUseCase(String intentName, '
              '{bool replaySafe = false}) {}\n'
              '}',
          'registerUseCase',
        );
        expect(boolParameters(flagged.single), <String>['replaySafe']);
      });
    });
  });
}
