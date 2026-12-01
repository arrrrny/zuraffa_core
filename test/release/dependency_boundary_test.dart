import 'dart:io';

import 'package:test/test.dart';

/// ZFC-017 Layer 1 — the dependency-floor gate (AGENTS.md rule 1).
///
/// The kernel is the only hand-written runtime in the Zuraffa v8 stack. Its
/// runtime dependency floor is exactly {zorphy, zorphy_annotation, meta,
/// logging} and nothing else. This test fails closed the moment `pubspec.yaml`
/// declares any other runtime package, or any `lib/**/*.dart` file imports or
/// exports a package outside that floor — in particular the tool-time packages
/// the codegen layer owns (analyzer, code_builder, dart_style, build_runner,
/// vm_service) and the storage/transport/util packages that must never leak
/// into the kernel (hive_ce, get_it, http, args, yaml, glob, archive).
///
/// `yaml` is itself on the forbidden list, so `pubspec.yaml` is parsed by hand
/// here rather than with `package:yaml` — the gate cannot depend on the very
/// package it forbids.
void main() {
  const runtimeAllowlist = <String>{
    'zorphy',
    'zorphy_annotation',
    'meta',
    'logging',
  };

  const forbiddenRuntimeDeps = <String>{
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

  test('pubspec runtime dependencies stay within the floor allowlist', () {
    final runtimeDeps = _readRuntimeDependencies('pubspec.yaml');

    final forbidden = runtimeDeps.intersection(forbiddenRuntimeDeps).toList()
      ..sort();
    expect(
      forbidden,
      isEmpty,
      reason:
          'Forbidden runtime dependency(ies) declared in pubspec.yaml: '
          '$forbidden. These belong to the codegen/tool layer, never the '
          'hand-written runtime kernel.',
    );

    final nonAllowlisted = runtimeDeps.difference(runtimeAllowlist).toList()
      ..sort();
    expect(
      nonAllowlisted,
      isEmpty,
      reason:
          'Non-allowlisted runtime dependency(ies) in pubspec.yaml: '
          '$nonAllowlisted. The kernel runtime floor is $runtimeAllowlist.',
    );
  });

  test(
    'every lib/**/*.dart import/export stays within the floor allowlist',
    () {
      final libPackages = _readLibPackageImports('lib');

      final forbidden = libPackages.intersection(forbiddenRuntimeDeps).toList()
        ..sort();
      expect(
        forbidden,
        isEmpty,
        reason:
            'lib/ imports/exports forbidden package(s): $forbidden. The kernel '
            'must not depend on tool-time or transport/storage packages.',
      );

      final nonAllowlisted = libPackages.difference(runtimeAllowlist).toList()
        ..sort();
      expect(
        nonAllowlisted,
        isEmpty,
        reason:
            'lib/ imports/exports package(s) outside the floor allowlist: '
            '$nonAllowlisted. Allowed: $runtimeAllowlist.',
      );
    },
  );
}

/// Parses the top-level `dependencies:` block of a pubspec and returns the set
/// of package names declared there. `dev_dependencies:` and deeper nested maps
/// are ignored — only direct runtime dependencies count toward the floor.
Set<String> _readRuntimeDependencies(String pubspecPath) {
  final file = File(pubspecPath);
  if (!file.existsSync()) {
    fail('pubspec.yaml not found at $pubspecPath');
  }

  final deps = <String>{};
  var inDependencies = false;

  for (final line in file.readAsStringSync().split('\n')) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) {
      continue;
    }

    // A column-0 key toggles which top-level block we are in. Both
    // `dependencies:` and `dependency_overrides:` count toward the runtime
    // floor — an override can redirect a transitive dependency, so ignoring it
    // would leave a hole in the fail-closed gate.
    if (!line.startsWith(' ')) {
      final topLevel = RegExp(r'^([A-Za-z0-9_]+):').firstMatch(line);
      final key = topLevel?.group(1);
      inDependencies = key == 'dependencies' || key == 'dependency_overrides';
      continue;
    }

    if (!inDependencies) {
      continue;
    }

    // Direct dependency entries sit at exactly two spaces of indentation;
    // anything deeper is a nested map (e.g. a path/git descriptor) and is not
    // itself a dependency name.
    final entry = RegExp(r'^  ([A-Za-z0-9_]+):').firstMatch(line);
    final name = entry?.group(1);
    if (name != null) {
      deps.add(name);
    }
  }

  return deps;
}

/// Recursively scans [dir] for `.dart` files and returns the set of package
/// names referenced by any `import`/`export` directive.
Set<String> _readLibPackageImports(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) {
    fail('lib directory not found at $dir');
  }

  // Matches every `package:` occurrence on a line, not just the first, so a
  // conditional import's fallback (`import 'package:a/a.dart' if (...)
  // 'package:b/b.dart';`) cannot smuggle a forbidden package past the gate.
  final importRe = RegExp(r'''package:([A-Za-z0-9_]+)/''');

  final packages = <String>{};
  final files =
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    for (final line in file.readAsStringSync().split('\n')) {
      for (final match in importRe.allMatches(line)) {
        packages.add(match.group(1)!);
      }
    }
  }

  return packages;
}
