import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// #74 acceptance: the catalog's plugin descriptions are validated against
/// reality.
///
/// `zfa catalog --json` (owned by `zuraffa_codegen`, L2) advertises plugins
/// whose descriptions name the `@Zfa*` decorators each plugin's emitter
/// consumes — e.g. the route plugin's description names `@ZfaRoute`. The defect
/// this issue documents is a catalogue that advertises annotations which resolve
/// in NO published package: a consumer cannot write the input the plugin is
/// designed to read.
///
/// This gate is the executable half of the ruling: every `@Zfa*` token a plugin
/// description mentions MUST resolve to a real annotation/type exported by
/// `zuraffa_core` (L1). The L1 surface is DERIVED from `lib/` via `package:
/// analyzer` (every public type declaration named `Zfa*`) instead of a hardcoded
/// one-entry map, so it cannot go stale and a token with no derived entry fails
/// the gate — a catalogue description cannot drift ahead of the surface it
/// claims to consume.
///
/// The catalogue descriptions are pinned here (the L2 catalogue is a separate
/// package) so the validation runs in THIS repo's suite against THIS repo's
/// surface — the contract the issue asks for, falsifiable on every commit.
///
/// Parsing is AST-level through `package:analyzer` (a dev dependency, so the
/// runtime dependency floor in dependency_boundary_test.dart is untouched).

/// Every node in [root]'s subtree, [root] included.
Iterable<AstNode> walk(AstNode root) sync* {
  yield root;
  for (final child in root.childEntities) {
    if (child is AstNode) yield* walk(child);
  }
}

/// The declared type name on a type-declaration node, or `null`.
String? typeDeclarationName(AstNode node) => switch (node) {
  ClassDeclaration c => c.namePart.typeName.lexeme,
  EnumDeclaration e => e.namePart.typeName.lexeme,
  MixinDeclaration m => m.name.lexeme,
  ExtensionDeclaration x => x.name?.lexeme,
  TypeAlias t => t.name.lexeme,
  _ => null,
};

/// The public L1 type names starting with `Zfa`, derived from `lib/` via AST.
///
/// This is the annotation surface the catalogue must resolve against. Deriving
/// it (rather than hardcoding it) means adding an L1 annotation widens the
/// accepted surface automatically and a stale hardcoded map cannot hide a drift.
Set<String> _derivedL1ZfaTypes() {
  final names = <String>{};
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    for (final node in walk(
      parseString(content: entity.readAsStringSync()).unit,
    )) {
      final name = typeDeclarationName(node);
      if (name != null && name.startsWith('Zfa') && !name.startsWith('_')) {
        names.add(name);
      }
    }
  }
  return names;
}

/// The `@Zfa*` tokens in [description] that [derived] does not contain.
Set<String> _unresolved(Set<String> derived, String description) {
  final token = RegExp(r'@(Zfa[A-Za-z0-9_]+)');
  return {
    for (final match in token.allMatches(description))
      if (!derived.contains(match.group(1)!)) match.group(1)!,
  };
}

void main() {
  // The plugin catalogue descriptions, as `zfa catalog --json` advertises them.
  // Each description names the `@Zfa*` decorator(s) the plugin's emitter reads.
  final catalogue = <String, String>{
    'route': 'Route plugin (typed @ZfaRoute, RouteParams, GoRouter)',
  };

  test('every @Zfa* named in a plugin catalogue description resolves in '
      'zuraffa_core', () {
    final derived = _derivedL1ZfaTypes();
    final unresolved = <String>{};
    for (final entry in catalogue.entries) {
      for (final name in _unresolved(derived, entry.value)) {
        unresolved.add('${entry.key}: @$name');
      }
    }
    expect(
      unresolved,
      isEmpty,
      reason:
          'the catalogue advertises @$unresolved but zuraffa_core (derived '
          'from lib/) exports no such annotation — an annotation ships only '
          'with a consuming emitter (issue #74). Add the type to L1 when the '
          'layer grows the decorator, or correct the plugin description.',
    );
  });

  test('the derived L1 Zfa* surface is non-empty and includes ZfaRoute', () {
    final derived = _derivedL1ZfaTypes();
    expect(
      derived,
      isNotEmpty,
      reason:
          'derived L1 Zfa* surface is empty — the AST scan is broken, the '
          'gate would be vacuous',
    );
    expect(
      derived,
      contains('ZfaRoute'),
      reason: 'ZfaRoute must be part of the derived L1 surface',
    );
  });

  test('the catalogue gate is not vacuous (a bogus annotation is flagged)', () {
    final derived = _derivedL1ZfaTypes();
    // A token L1 does not export must be flagged, not silently pass.
    expect(
      _unresolved(derived, 'Reaction plugin (typed @ZfaBogusNotAL1Annotation)'),
      {'ZfaBogusNotAL1Annotation'},
      reason: 'an annotation L1 does not export is flagged',
    );
  });
}
