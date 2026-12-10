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
// Parsing is AST-level through `package:analyzer` (a dev dependency, so the
// runtime dependency floor in `dependency_boundary_test.dart` is untouched) so
// the gate reads the declared type node rather than regexing declaration text:
// `final bool eager = true;` and `bool? eager;` are as bool-typed as a bare
// `bool eager;`, while a `bool` that merely appears in a method body or inside
// a `void Function(bool)` parameter type is not a parameter type at all.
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

/// The `class [className]` declaration in [source], or `null` when the class
/// is absent.
ClassDeclaration? classDeclaration(String source, String className) {
  for (final node in walk(parseString(content: source).unit)) {
    if (node is ClassDeclaration &&
        node.namePart.typeName.lexeme == className) {
      return node;
    }
  }
  return null;
}

/// Every method declaration named [methodName] in [source].
List<MethodDeclaration> methodDeclarations(String source, String methodName) =>
    [
      for (final node in walk(parseString(content: source).unit))
        if (node is MethodDeclaration && node.name.lexeme == methodName) node,
    ];

/// Whether [type] is a declared `bool` — `bool` or `bool?`.
///
/// The nullability marker is a separate `question` token, so `bool?` matches
/// the same `NamedType`; a function type's *return* type is what a parameter
/// carries here, so `void Function(bool x) f` is a `void` parameter.
bool isBoolType(TypeAnnotation? type) =>
    type is NamedType && type.name.lexeme == 'bool';

/// The `bool`-typed fields declared directly on [node], as their names.
List<String> boolFields(ClassDeclaration node) => [
  for (final field in node.body.members.whereType<FieldDeclaration>())
    if (isBoolType(field.fields.type))
      for (final variable in field.fields.variables) variable.name.lexeme,
];

/// The `bool`-typed parameters of [parameters], as their names.
List<String> boolParameters(FormalParameterList? parameters) => [
  for (final parameter in parameters?.parameters ?? const <FormalParameter>[])
    if (isBoolType(parameter.type))
      if (parameter.name case final name?) name.lexeme,
];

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
      final descriptor = classDeclaration(
        specSource,
        r'$ZfaDiBootstrapDescriptor',
      );
      expect(
        descriptor,
        isNotNull,
        reason: 'the descriptor must be found for this gate to mean anything',
      );
      expect(boolFields(descriptor!), isEmpty);
      final declaration = descriptor.toSource();
      expect(declaration, contains('ZfaSingletonPolicy singletonPolicy;'));
      expect(declaration, contains('ZfaRecoveryPolicy recoveryPolicy;'));
      // The two flags this replaced stay gone.
      expect(declaration, isNot(contains('eagerSingletons')));
      expect(declaration, isNot(contains('recoverOnStartup: bool')));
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
      final declarations = methodDeclarations(
        supervisorSource,
        'registerUseCase',
      ).where((m) => m.toSource().contains('void registerUseCase'));
      expect(
        declarations,
        isNotEmpty,
        reason: 'the method must be found for this gate to mean anything',
      );
      for (final declaration in declarations) {
        expect(boolParameters(declaration.parameters), isEmpty);
        expect(declaration.toSource(), isNot(contains('replaySafe')));
      }
    });

    test('ZfaWalJournal.appendIntent takes no `replaySafe: bool`', () {
      final declarations = methodDeclarations(journalSource, 'appendIntent');
      expect(declarations, isNotEmpty);
      for (final declaration in declarations) {
        expect(boolParameters(declaration.parameters), isEmpty);
        expect(declaration.toSource(), isNot(contains('bool replaySafe')));
      }
    });

    group('the gate is not vacuous', () {
      List<String> fieldsOf(String body) => boolFields(
        classDeclaration(
          'class \$ZfaDiBootstrapDescriptor {\n$body\n}',
          r'$ZfaDiBootstrapDescriptor',
        )!,
      );

      List<String> registerUseCaseParameters(String declaration) =>
          boolParameters(
            methodDeclarations(
              'class ZfaSupervisor {\n  $declaration\n}',
              'registerUseCase',
            ).single.parameters,
          );

      test('a bare bool field on the descriptor is flagged', () {
        expect(fieldsOf('  final bool eagerSingletons;'), <String>[
          'eagerSingletons',
        ]);
      });

      test('an initialized bool field is flagged', () {
        expect(fieldsOf('  final bool eagerSingletons = true;'), <String>[
          'eagerSingletons',
        ]);
      });

      test('a nullable bool field is flagged', () {
        expect(fieldsOf('  bool? eagerSingletons;'), <String>[
          'eagerSingletons',
        ]);
      });

      test('a bool parameter on registerUseCase is flagged', () {
        expect(
          registerUseCaseParameters(
            'void registerUseCase(String intentName, '
            '{bool replaySafe = false}) {}',
          ),
          <String>['replaySafe'],
        );
      });

      test('a nullable bool parameter is flagged', () {
        expect(
          registerUseCaseParameters(
            'void registerUseCase(String intentName, '
            '{bool? replaySafe}) {}',
          ),
          <String>['replaySafe'],
        );
      });

      test('a bool local in the body is not a parameter', () {
        expect(
          registerUseCaseParameters(
            'void registerUseCase(String intentName) {\n'
            '    bool replayed = false;\n'
            '    if (replayed) registerUseCase(intentName);\n'
            '  }',
          ),
          isEmpty,
        );
      });

      test('a bool inside a function-typed parameter is not the parameter '
          'type', () {
        expect(
          registerUseCaseParameters(
            'void registerUseCase(void Function(bool replayed) '
            'onIntent) {}',
          ),
          isEmpty,
        );
      });
    });
  });
}
