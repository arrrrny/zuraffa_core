// Import-cycle gate (issue #708).
//
// The kernel must be free of import cycles: no set of `lib/` sources may
// import each other in a loop. A cycle forces a barrel import (or a
// bidirectional type dependency) that the mutation gate cannot scope tightly
// and that makes incremental compilation brittle. This gate is source-level
// and dependency-free by necessity — the same reason
// `durable_runtime_boundary_test.dart` is: a gate that needed `package:analyzer`
// would itself violate the dependency floor it participates in (AGENTS.md
// rule 1). It fails closed: any cycle in `lib/**/*.dart` is a test failure
// naming the full path.

import 'dart:io';

import 'package:test/test.dart';

/// The internal import edges of every `lib/**/*.dart` source, as
/// `importer -> {imported}` with both sides normalized to `lib/...` paths.
Map<String, Set<String>> _internalImportGraph() {
  final graph = <String, Set<String>>{};
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    throw StateError('lib/ not found — run this test from the package root');
  }
  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final from = _normalize(entity.path);
    final imports = _importTargets(entity.readAsStringSync(), from);
    graph.putIfAbsent(from, () => <String>{});
    for (final to in imports) {
      graph[from]!.add(to);
    }
  }
  return graph;
}

String _normalize(String path) =>
    path.replaceAll('\\', '/').replaceAll(RegExp('^\./'), '');

/// Resolves the `lib/`-relative target of each import line in [source], or
/// skips it when the target is outside the package (a dependency) or does not
/// resolve to a real file.
Set<String> _importTargets(String source, String from) {
  final targets = <String>{};
  for (final line in source.split('\n')) {
    final match = RegExp(r"^\s*import\s+'([^']+)'\s*;").firstMatch(line);
    if (match == null) continue;
    final target = _resolve(match.group(1)!, from);
    if (target != null) targets.add(target);
  }
  return targets;
}

/// Maps an import URI to its `lib/`-relative file path, or `null` when it is
/// not an internal edge. Handles relative URIs (`'x.dart'`, `'../x.dart'`) and
/// the package self-reference (`package:zuraffa_core/...`); bare relative URIs
/// without a leading `./` are also relative (Dart allows both).
String? _resolve(String uri, String from) {
  String base;
  if (uri.startsWith('package:zuraffa_core/')) {
    base = uri.substring('package:zuraffa_core/'.length);
  } else if (uri.startsWith('package:')) {
    return null; // an external dependency — not an internal edge
  } else if (uri.startsWith('.')) {
    base = _normalize(
      '${_dirname(from)}/${uri.replaceAll(RegExp(r'^\./'), '')}',
    );
  } else {
    // bare relative: Dart treats 'x.dart' as './x.dart'
    base = _normalize('${_dirname(from)}/$uri');
  }
  for (final candidate in <String>[
    base,
    '$base.dart',
    '$base/index.dart',
  ]) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

String _dirname(String path) {
  final idx = path.lastIndexOf('/');
  return idx <= 0 ? '' : path.substring(0, idx);
}

/// Every cycle in [graph] as an ordered path (the closing edge implied).
Set<List<String>> _findCycles(Map<String, Set<String>> graph) {
  const white = 0, gray = 1, black = 2;
  final color = <String, int>{};
  final cycles = <List<String>>{};
  final stack = <String>[];

  void dfs(String node) {
    color[node] = gray;
    stack.add(node);
    for (final next in graph[node] ?? <String>{}) {
      switch (color[next] ?? white) {
        case gray:
          final start = stack.indexOf(next);
          if (start >= 0) cycles.add(stack.sublist(start).toList());
          break;
        case white:
          dfs(next);
          break;
        default:
          break;
      }
    }
    stack.removeLast();
    color[node] = black;
  }

  for (final node in graph.keys.toList()..sort()) {
    if ((color[node] ?? white) == white) dfs(node);
  }
  return cycles;
}

void main() {
  test('lib/ import graph is acyclic (issue #708)', () {
    final graph = _internalImportGraph();
    final cycles = _findCycles(graph).map((c) {
      // close the loop for a readable path
      return [...c, c.first];
    }).toList()..sort((a, b) => a.join('-').compareTo(b.join('-')));

    expect(
      cycles,
      isEmpty,
      reason: 'import cycles found in lib/ '
          '(${cycles.length}); each is a cycle of internal imports. '
          'Break them by extracting shared leaf types or replacing barrel '
          'imports with direct src/ imports (issue #708):\n'
          '${cycles.map((c) => '  ${c.join(' -> ')}').join('\n')}',
    );
  });
}