// Dependency-boundary release gate (ZFC-017).
//
// `AGENTS.md` rule 1 states the dependency FLOOR: `zorphy` (plus
// `zorphy_annotation`, `meta`, `logging`), with one recorded exception: the
// core DI/durable tier carries `sqlite3` for the real Sqlite arm
// (zuraffa_core#591, zuraffa_codegen#1958/#1970). This gate is the executable
// half of that sentence — it fails closed on any other runtime package, on any
// of the twelve tool-time packages the floor must never re-acquire, and on any
// `package:` import under `lib/` that is not one of the five allowed names.
//
// The check runs over TWO sources so a violation cannot hide in either:
//
//   * `pubspec.yaml` — the DECLARED runtime dependencies (the `dependencies:`
//     block only; `dev_dependencies:` is the tool-time half and legitimately
//     carries `build_runner`/`test`/`lints`, which a runtime must not).
//     Parsed with a small dependency-free reader that handles both block and
//     flow mappings and strips comments: a YAML package here would be a
//     tool-time dependency that risks the very floor this gate enforces, and
//     `pubspec.yaml` is outside this issue's scope, so the reader stays
//     dependency-free but closed against flow-style and comment bypasses.
//   * `lib/**` — the IMPORTED package URIs, read with `package:analyzer` AST
//     (a dev dependency, not a runtime/lib import), because a dependency that
//     is never imported is dead weight while an import that is never declared
//     is a transitively-available package slipping in through the resolved
//     graph. AST reading removes the regex's false positives/negatives on
//     import syntax.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// The five names the kernel's dependency floor permits (AGENTS.md rule 1), including the recorded `sqlite3` exception for the core DI/durable tier (zuraffa_core#591).
const Set<String> allowedRuntimePackages = <String>{
  'zorphy',
  'zorphy_annotation',
  'meta',
  'logging',
  // sqlite3 — the core DI/durable tier opens real Sqlite storage: the
  // regenerated zuraffa_core bootstrap wires SqliteDurableStorage
  // (zuraffa_codegen#1958/#1970, zuraffa_core#591), which imports
  // package:sqlite3. Recorded architecture decision (the durable tier is
  // platform-bound and legitimately needs sqlite3), not a silent widening.
  'sqlite3',
};

/// The tool-time packages the runtime must never re-acquire.
///
/// Each of these drags a compiler, a Flutter engine, a service isolate, a
/// database driver, a service locator or an HTTP client into a package whose
/// whole point is that it emits nothing at runtime (AGENTS.md rules 1 and 5).
const Set<String> forbiddenRuntimePackages = <String>{
  'analyzer',
  'code_builder',
  'dart_style',
  'build_runner',
  'vm_service',
  'hive_ce',
  'get_it',
  'http',
  'args',
  'yaml',
  'glob',
  'archive',
};

/// The package this test lives in; `lib/` may reference itself.
const String _self = 'zuraffa_core';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final runtimeDeps = _declaredDependencies(pubspec, 'dependencies');
  final devDeps = _declaredDependencies(pubspec, 'dev_dependencies');

  group('pubspec runtime dependencies', () {
    test('declares only packages from the floor', () {
      final overflow = runtimeDeps.difference(allowedRuntimePackages);
      expect(
        overflow,
        isEmpty,
        reason:
            'AGENTS.md rule 1 pins the runtime floor to '
            '$allowedRuntimePackages — add the name to the floor (and to '
            'allowedRuntimePackages in this gate) or remove the dependency',
      );
    });

    test(
      'declares zorphy_annotation — the runtime seam this package needs',
      () {
        // `ZorphyEntityDescriptor`, `ZorphyPatch` and `ZorphyWireMode` all come
        // from the annotation package; `zorphy` itself is the GENERATOR and may
        // sit in dev_dependencies (it does). The annotation package is the one
        // the kernel cannot compile without.
        expect(runtimeDeps, contains('zorphy_annotation'));
      },
    );

    test('declares the named floor in one section or the other', () {
      final declared = <String>{...runtimeDeps, ...devDeps};
      expect(
        declared.intersection(allowedRuntimePackages),
        allowedRuntimePackages,
        reason:
            'every name in the floor must be declared somewhere so the '
            'version pinning stays visible in pubspec.yaml',
      );
    });

    test('declares none of the twelve forbidden tool-time packages', () {
      final leaked = runtimeDeps.intersection(forbiddenRuntimePackages);
      expect(
        leaked,
        isEmpty,
        reason:
            'these packages are tool-time only; a runtime dependency on any '
            'of them breaks the zero-tool-time contract (AGENTS.md rule 5)',
      );
    });
  });

  group('lib/ package imports', () {
    final imported = _libPackageImports(Directory('lib'));

    test('imports only floor packages (plus itself)', () {
      final allowed = <String>{...allowedRuntimePackages, _self};
      final overflow = imported.difference(allowed);
      expect(
        overflow,
        isEmpty,
        reason:
            'lib/ may only import $allowed — an imported but undeclared '
            'package arrives transitively and silently widens the floor',
      );
    });

    test('imports none of the twelve forbidden tool-time packages', () {
      final leaked = imported.intersection(forbiddenRuntimePackages);
      expect(
        leaked,
        isEmpty,
        reason: 'a forbidden package reached lib/ through an import',
      );
    });

    test('actually scans a non-empty lib/ tree', () {
      // Guard against the gate turning vacuous: a renamed or emptied lib/
      // directory would make both assertions above trivially true.
      expect(Directory('lib').existsSync(), isTrue);
      expect(imported, isNotEmpty);
    });
  });

  group('the gate is not vacuous', () {
    test('a runtime dependency outside the floor is flagged (block style)', () {
      final sample = _declaredDependencies(
        'name: probe\n'
            'dependencies:\n'
            '  zorphy_annotation: ^3.0.0-dev.10\n'
            '  http: ^1.2.0\n',
        'dependencies',
      );
      expect(sample.difference(allowedRuntimePackages), <String>{'http'});
    });

    test('a flow-style runtime dependency outside the floor is flagged', () {
      // The bypass the old indent-only reader missed: an inline flow mapping
      // hiding a forbidden runtime dep.
      final sample = _declaredDependencies(
        'name: probe\n'
            'dependencies: {zorphy_annotation: ^3.0.0, http: ^1.2.0}\n',
        'dependencies',
      );
      expect(sample.difference(allowedRuntimePackages), <String>{'http'});
    });

    test('a comment-hidden forbidden runtime dependency is flagged', () {
      final sample = _declaredDependencies(
        'name: probe\n'
            'dependencies:\n'
            '  zorphy_annotation: ^3.0.0\n'
            '  http: ^1.2.0 # kept out of the runtime floor\n',
        'dependencies',
      );
      expect(sample.difference(allowedRuntimePackages), <String>{'http'});
    });

    test('a forbidden import under lib/ is flagged (AST)', () {
      final sample = '''
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
export 'package:vm_service/vm_service.dart';
''';
      expect(
        _packageNamesIn(source: sample).intersection(forbiddenRuntimePackages),
        <String>{'analyzer', 'vm_service'},
      );
    });

    test('dev_dependencies are not mistaken for runtime dependencies', () {
      final sample = _declaredDependencies(
        'name: probe\n'
            'dependencies:\n'
            '  meta: ^1.19.0\n'
            'dev_dependencies:\n'
            '  build_runner: ^2.16.1\n'
            '  test: ^1.32.0\n',
        'dependencies',
      );
      expect(sample, <String>{'meta'});
    });
  });
}

/// Every node in [root]'s subtree, [root] included.
Iterable<AstNode> walk(AstNode root) sync* {
  yield root;
  for (final child in root.childEntities) {
    if (child is AstNode) yield* walk(child);
  }
}

/// Every package name referenced by an `import`/`export` under [lib], read
/// from the AST (so comments and string literals cannot spoof or hide a
/// `package:` URI).
Set<String> _libPackageImports(Directory lib) => {
  for (final entity in lib.listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      ..._packageNamesIn(source: entity.readAsStringSync()),
};

/// Records the package name a `package:<name>/…` URI refers to.
///
/// The directive's URI string includes the surrounding quotes, so they are
/// stripped before the `package:` prefix is checked.
void _addPackageName(Set<String> names, String uri) {
  var u = uri;
  if (u.length >= 2 && (u.startsWith('"') || u.startsWith("'"))) {
    u = u.substring(1, u.length - 1);
  }
  if (!u.startsWith('package:')) return;
  final rest = u.substring('package:'.length);
  final slash = rest.indexOf('/');
  names.add(slash == -1 ? rest : rest.substring(0, slash));
}

/// Every package name in a `package:<name>/…` import or export directive in
/// [source], read from the AST.
Set<String> _packageNamesIn({required String source}) {
  final names = <String>{};
  for (final node in walk(parseString(content: source).unit)) {
    if (node is ImportDirective) {
      _addPackageName(names, node.uri.toString());
    } else if (node is ExportDirective) {
      _addPackageName(names, node.uri.toString());
    }
  }
  return names;
}

/// The DIRECT children of [section] in [pubspec], as a name set — block and
/// flow mappings, comments stripped.
///
/// Dependency-free on purpose (a YAML package here would be a tool-time
/// dependency that risks the floor this gate enforces). Handles:
///  * block mappings (`dependencies:` then two-space-indented `name: …`,
///    including `name:` with a nested map value — the name is the key);
///  * flow mappings on the section line or as a two-space value
///    (`dependencies: {a: ^1, b: ^2}`), which the indent-only reader missed;
///  * `#` comments (stripped outside quotes) so a commented-out forbidden dep
///    is not read and an inline comment does not corrupt the value.
Set<String> _declaredDependencies(String pubspec, String section) {
  final names = <String>{};
  final lines = _stripComments(pubspec).split('\n');
  var inside = false;
  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    final indent = _indentOf(line);
    final content = line.trim();
    if (indent == 0) {
      inside =
          content == '$section:' ||
          (content.startsWith('$section:') &&
              content.length > '$section:'.length);
      if (inside) {
        final rest = content.substring('$section:'.length).trim();
        if (rest.startsWith('{')) _addFlowEntries(names, rest);
      }
      continue;
    }
    if (!inside) continue;
    if (indent != 2) {
      continue; // direct children only; nested values are not deps
    }
    if (content.startsWith('{')) {
      _addFlowEntries(names, content);
      continue;
    }
    final name = _depName(content);
    if (name != null) names.add(name);
  }
  return names;
}

/// Adds the names from a flow mapping body `{a: ^1, b: ^2}` to [names].
void _addFlowEntries(Set<String> names, String body) {
  var inner = body.trim();
  if (inner.startsWith('{')) inner = inner.substring(1);
  if (inner.endsWith('}')) inner = inner.substring(0, inner.length - 1);
  // Split top-level commas (no nested braces in a dependency map).
  for (final entry in _splitTopLevelCommas(inner)) {
    final colon = entry.indexOf(':');
    if (colon <= 0) continue;
    final name = entry.substring(0, colon).trim();
    if (name.isNotEmpty) names.add(name);
  }
}

/// Splits [input] on commas not nested inside braces/brackets/quotes.
Iterable<String> _splitTopLevelCommas(String input) sync* {
  final buffer = StringBuffer();
  var depth = 0;
  var quote = '';
  for (final ch in input.split('')) {
    if (quote.isNotEmpty) {
      buffer.write(ch);
      if (ch == quote) quote = '';
      continue;
    }
    if (ch == '"' || ch == "'") {
      quote = ch;
      buffer.write(ch);
      continue;
    }
    if (ch == '{' || ch == '[') {
      depth++;
      buffer.write(ch);
      continue;
    }
    if (ch == '}' || ch == ']') {
      depth--;
      buffer.write(ch);
      continue;
    }
    if (ch == ',' && depth == 0) {
      yield buffer.toString();
      buffer.clear();
      continue;
    }
    buffer.write(ch);
  }
  if (buffer.isNotEmpty) yield buffer.toString();
}

/// Removes `#` comments from [source], respecting single/double quotes.
String _stripComments(String source) => source
    .split('\n')
    .map((line) {
      final buffer = StringBuffer();
      var quote = '';
      for (var i = 0; i < line.length; i++) {
        final ch = line[i];
        if (quote.isNotEmpty) {
          buffer.write(ch);
          if (ch == quote) quote = '';
          continue;
        }
        if (ch == '"' || ch == "'") {
          quote = ch;
          buffer.write(ch);
          continue;
        }
        if (ch == '#') break; // rest is a comment
        buffer.write(ch);
      }
      return buffer.toString();
    })
    .join('\n');

/// The leading-space count of [line].
int _indentOf(String line) {
  var indent = 0;
  while (indent < line.length && line[indent] == ' ') {
    indent++;
  }
  return indent;
}

/// The dependency name a direct-child line declares, or `null` for a comment,
/// a blank line or a line that is not `name:` (or `name: {` flow form, whose
/// name is still the key).
String? _depName(String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || trimmed.startsWith('#')) return null;
  final match = RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:').firstMatch(trimmed);
  return match?.group(1);
}
