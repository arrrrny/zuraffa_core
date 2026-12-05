import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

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
/// description mentions MUST resolve to a real annotation exported by
/// `zuraffa_core` (L1). A description naming `@ZfaRoute` is checked against the
/// actual [ZfaRoute] type via [zfaAnnotationTypes]; a token with no entry there
/// fails the gate, so a catalogue description cannot drift ahead of the surface
/// it claims to consume.
///
/// The catalogue descriptions are pinned here (the L2 catalogue is a separate
/// package) so the validation runs in THIS repo's suite against THIS repo's
/// surface — the contract the issue asks for, falsifiable on every commit.
void main() {
  // The `@Zfa*` annotation types `zuraffa_core` actually exports (L1). Layer 0
  // decorators (`@Zorphy*`) live in zorphy_annotation and are intentionally
  // absent: this map is the L1 architectural-decorator surface only.
  final zfaAnnotationTypes = <String, Type>{'ZfaRoute': ZfaRoute};

  // The plugin catalogue descriptions, as `zfa catalog --json` advertises them.
  // Each description names the `@Zfa*` decorator(s) the plugin's emitter reads.
  final catalogue = <String, String>{
    'route': 'Route plugin (typed @ZfaRoute, RouteParams, GoRouter)',
  };

  test('every @Zfa* named in a plugin catalogue description resolves in '
      'zuraffa_core', () {
    final token = RegExp(r'@(Zfa[A-Za-z0-9_]+)');
    final unresolved = <String>{};

    for (final entry in catalogue.entries) {
      final tokens = token
          .allMatches(entry.value)
          .map((m) => m.group(1)!)
          .toSet();
      for (final name in tokens) {
        if (!zfaAnnotationTypes.containsKey(name)) {
          unresolved.add('${entry.key}: @$name');
        }
      }
    }

    expect(
      unresolved,
      isEmpty,
      reason:
          'the catalogue advertises @$unresolved but zuraffa_core exports no '
          'such annotation — an annotation ships only with a consuming emitter '
          '(issue #74). Add the type to zfaAnnotationTypes when L1 grows the '
          'decorator, or correct the plugin description.',
    );
  });

  test('the catalogue gate is not vacuous', () {
    // A description naming an annotation L1 does not export is flagged.
    final token = RegExp(r'@(Zfa[A-Za-z0-9_]+)');
    final sample = 'Reaction plugin (typed @ZfaReaction)';
    final names = token.allMatches(sample).map((m) => m.group(1)!).toSet();
    expect(names, <String>{'ZfaReaction'});
    expect(zfaAnnotationTypes.containsKey('ZfaReaction'), isFalse);
  });
}
