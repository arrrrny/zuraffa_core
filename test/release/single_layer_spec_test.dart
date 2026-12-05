// Single-`ZfaLayerSpec` gate (ZFC-024, issue #81).
//
// `ZfaLayerSpec` is THE Layer 3 self-host descriptor. AGENTS.md rule 1 (the
// dependency floor / single-source-of-truth layering) forbids Layer 2 from
// re-declaring a Layer 1 type: when `zuraffa_codegen` carried its own
// `ZfaLayerSpec`, the kernel's descriptor existed twice and the two could
// drift. This gate fails closed on any re-declaration — it requires EXACTLY
// ONE `class ZfaLayerSpec` under `lib/`.
//
// The duplicate that motivated this gate lived in a sibling repo
// (`zuraffa_codegen/lib/src/self_host/zfa_layer_spec.dart`); deleting a file in
// another repository is outside this package's blast radius and is tracked as a
// cross-repo follow-up. What lives HERE is the fail-closed guard that keeps the
// kernel's own declaration singular.
//
// Parsing is source-level and dependency-free by necessity (AGENTS.md rule 1;
// see `dependency_boundary_test.dart`).

import 'dart:io';

import 'package:test/test.dart';

/// Every `class ZfaLayerSpec` declaration under the given sources, as
/// `path:line`.
List<String> layerSpecDeclarations(Map<String, String> sources) {
  final decl = RegExp(
    r'''^\s*(?:abstract\s+|base\s+|final\s+|sealed\s+|interface\s+)*class\s+ZfaLayerSpec\b''',
  );
  final found = <String>[];
  for (final entry in sources.entries) {
    final lines = entry.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (decl.hasMatch(lines[i])) found.add('${entry.key}:${i + 1}');
    }
  }
  return found;
}

Map<String, String> _libSources() => {
  for (final entity in Directory('lib').listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      entity.path.replaceAll(r'\', '/'): entity.readAsStringSync(),
};

void main() {
  group('single ZfaLayerSpec (ZFC-024, issue #81)', () {
    test('the kernel declares exactly one ZfaLayerSpec', () {
      expect(
        layerSpecDeclarations(_libSources()),
        hasLength(1),
        reason:
            'Layer 1 owns one ZfaLayerSpec; a re-declaration is Layer 2 '
            'reaching into Layer 1 (AGENTS.md rule 1)',
      );
    });

    group('the gate is not vacuous', () {
      test('a second declaration is flagged', () {
        final found = layerSpecDeclarations({
          'lib/src/runtime/layer/zfa_layer_spec.dart':
              'final class ZfaLayerSpec {}\n',
          'lib/src/runtime/layer/extra.dart': 'class ZfaLayerSpec {}\n',
        });
        expect(found, hasLength(2));
      });

      test('zero declarations is flagged (not exactly one)', () {
        expect(
          layerSpecDeclarations({'lib/src/runtime/x.dart': 'class A {}\n'}),
          isEmpty,
        );
      });
    });
  });
}
