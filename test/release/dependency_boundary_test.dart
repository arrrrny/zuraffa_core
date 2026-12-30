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
//   * `lib/**` — the IMPORTED package URIs, because a dependency that is never
//     imported is dead weight while an import that is never declared is a
//     transitively-available package slipping in through the resolved graph.
//
// Parsing is dependency-free by necessity: a gate that needed a YAML package
// would itself violate the boundary it enforces.

import 'dart:io';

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
    test('a runtime dependency outside the floor is flagged', () {
      final sample = _declaredDependencies(
        'name: probe\n'
            'dependencies:\n'
            '  zorphy_annotation: ^3.0.0-dev.10\n'
            '  http: ^1.2.0\n',
        'dependencies',
      );
      expect(sample.difference(allowedRuntimePackages), <String>{'http'});
    });

    test('a forbidden import under lib/ is flagged', () {
      final sample = _packageNamesIn('''
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
export 'package:vm_service/vm_service.dart';
''');
      expect(sample.intersection(forbiddenRuntimePackages), <String>{
        'analyzer',
        'vm_service',
      });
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

/// The DIRECT children of [section] in [pubspec], as a name set.
///
/// Dependency-free on purpose (see the file header). A direct child is a line
/// indented by exactly two spaces while the scan is inside [section]; any
/// unindented, non-comment line opens a new top-level key and therefore ends
/// the section. Comments and blank lines are skipped.
Set<String> _declaredDependencies(String pubspec, String section) {
  final names = <String>{};
  var inside = false;
  for (final line in pubspec.split('\n')) {
    final content = line.trimRight();
    final indent = _indentOf(content);
    if (indent == 0 && content.isNotEmpty && !content.startsWith('#')) {
      inside = content.trim() == '$section:';
      continue;
    }
    if (!inside || indent != 2) continue;
    final name = _depName(content);
    if (name != null) names.add(name);
  }
  return names;
}

/// The leading-space count of [line].
int _indentOf(String line) {
  var indent = 0;
  while (indent < line.length && line[indent] == ' ') {
    indent++;
  }
  return indent;
}

/// The dependency name a direct-child line declares, or `null` for a comment,
/// a blank line or a line that is not `name:`.
String? _depName(String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || trimmed.startsWith('#')) return null;
  final match = RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:').firstMatch(trimmed);
  return match?.group(1);
}

/// Every package name referenced by an `import`/`export` under [lib], across
/// every `.dart` file.
Set<String> _libPackageImports(Directory lib) => {
  for (final entity in lib.listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      ..._packageNamesIn(entity.readAsStringSync()),
};

/// Every package name in a `package:<name>/…` import or export in [source].
Set<String> _packageNamesIn(String source) {
  final directive = RegExp(
    r'''^\s*(?:import|export)\s+['"]package:([A-Za-z_][A-Za-z0-9_]*)/''',
    multiLine: true,
  );
  return {for (final match in directive.allMatches(source)) match.group(1)!};
}
