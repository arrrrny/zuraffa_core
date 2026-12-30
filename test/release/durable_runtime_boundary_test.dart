// Durable/runtime effect-domain boundary gate (ZFC-024, issue #81).
//
// The kernel is split by effect domain: `lib/src/durable/` is the persistent
// substrate, `lib/src/runtime/` is the ephemeral execution tier. The boundary
// is one-directional — the durable domain MAY import the runtime domain, but a
// runtime source MUST NOT import a durable source. This gate fails closed on
// any runtime -> durable import.
//
// Parsing is source-level and dependency-free by necessity (the same reason
// `dependency_boundary_test.dart` is): a gate that needed `package:analyzer`
// would itself violate the dependency floor it is part of enforcing (AGENTS.md
// rule 1). An import is attributed to the durable domain when its resolved
// path lands under `lib/src/durable/`.

import 'dart:io';

import 'package:test/test.dart';

/// A runtime source importing a durable source, as `path:line: target`.
List<String> runtimeToDurableViolations(Map<String, String> sources) {
  final violations = <String>[];
  for (final entry in sources.entries) {
    final path = entry.key;
    if (!path.startsWith('lib/src/runtime/')) continue;
    final lines = entry.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final target = _resolvedImportTarget(lines[i], path);
      if (target != null && target.startsWith('lib/src/durable/')) {
        violations.add('$path:${i + 1}: runtime imports durable $target');
      }
    }
  }
  return violations;
}

/// The `lib/`-rooted path an `import`/`export` line resolves to, or `null`.
///
/// Handles both relative URIs (`../../durable/store/x.dart`) and the package
/// self-reference (`package:zuraffa_core/src/durable/...`).
String? _resolvedImportTarget(String line, String fromPath) {
  final match = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''')
      .firstMatch(line);
  if (match == null) return null;
  final uri = match.group(1)!;
  if (uri.startsWith('package:zuraffa_core/')) {
    return 'lib/${uri.substring('package:zuraffa_core/'.length)}';
  }
  if (!uri.startsWith('.')) return null; // dart: / package:other — not ours.
  final fromDir = fromPath.substring(0, fromPath.lastIndexOf('/'));
  final segments = <String>[...fromDir.split('/')];
  for (final part in uri.split('/')) {
    if (part == '.' || part.isEmpty) continue;
    if (part == '..') {
      if (segments.isNotEmpty) segments.removeLast();
    } else {
      segments.add(part);
    }
  }
  return segments.join('/');
}

/// The real `lib/` sources as a path -> content map.
Map<String, String> _libSources() => {
  for (final entity in Directory('lib').listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      entity.path.replaceAll(r'\', '/'): entity.readAsStringSync(),
};

void main() {
  group('durable/runtime boundary (ZFC-024, issue #81)', () {
    test('the kernel is actually split into both effect domains', () {
      final sources = _libSources();
      expect(
        sources.keys.any((p) => p.startsWith('lib/src/durable/')),
        isTrue,
        reason: 'lib/src/durable/ must exist — the durable substrate',
      );
      expect(
        sources.keys.any((p) => p.startsWith('lib/src/runtime/')),
        isTrue,
        reason: 'lib/src/runtime/ must exist — the ephemeral runtime',
      );
    });

    test('no runtime source imports the durable domain', () {
      expect(
        runtimeToDurableViolations(_libSources()),
        isEmpty,
        reason:
            'the effect-domain boundary is one-directional: durable may import '
            'runtime, never the reverse',
      );
    });

    group('the gate is not vacuous', () {
      test('a relative runtime -> durable import is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/src/runtime/controller/x.dart':
              "import '../../durable/store/zfa_store.dart';\n",
        });
        expect(violations, hasLength(1));
        expect(violations.single, contains('runtime imports durable'));
      });

      test('a package self-reference runtime -> durable import is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/src/runtime/signals/y.dart': "import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';\n",
        });
        expect(violations, hasLength(1));
      });

      test('a durable -> runtime import is allowed', () {
        final violations = runtimeToDurableViolations({
          'lib/src/durable/store/z.dart':
              "import '../../runtime/failure/result.dart';\n",
        });
        expect(violations, isEmpty);
      });

      test('a runtime -> runtime import is allowed', () {
        final violations = runtimeToDurableViolations({
          'lib/src/runtime/context/z.dart':
              "import '../failure/app_failure.dart';\n",
        });
        expect(violations, isEmpty);
      });

      // Issue #683: the runtime tier is wider than `lib/src/runtime/`. The DI
      // composition root, the infrastructure storage adapters, the persistence
      // seam and the two public entrypoints must not reach into durable
      // internals either — each gets a non-vacuity probe below.
      test('a lib/src/di/ source importing durable internals is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/src/di/zfa_container.dart':
              "import '../durable/store/zfa_store.dart';\n",
        });
        expect(violations, hasLength(1));
        expect(violations.single, contains('runtime imports durable'));
      });

      test('a lib/src/infrastructure/ source importing durable internals is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/src/infrastructure/zfa_json_storage.dart':
              "import '../durable/store/zfa_store.dart';\n",
        });
        expect(violations, hasLength(1));
      });

      test(
        'a lib/src/persistence/ source importing durable internals is flagged',
        () {
          final violations = runtimeToDurableViolations({
            'lib/src/persistence/file_wal_store_datasource.dart':
                "import '../durable/store/zfa_store.dart';\n",
          });
          expect(violations, hasLength(1));
        },
      );

      test('the lib/durable.dart entrypoint importing durable internals is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/durable.dart': "import './src/durable/store/zfa_store.dart';\n",
        });
        expect(violations, hasLength(1));
      });

      test('the lib/zuraffa_core.dart entrypoint importing durable internals is flagged', () {
        final violations = runtimeToDurableViolations({
          'lib/zuraffa_core.dart':
              "import './src/durable/store/zfa_store.dart';\n",
        });
        expect(violations, hasLength(1));
      });

      // Negative controls: a barrel re-exporting the domain it lives in is the
      // barrel contract, not a bypass, and importing the durable public BARREL
      // (not its internals) is a legitimate dependency.
      test(
        'the lib/durable.dart barrel re-exporting durable is not a violation',
        () {
          final violations = runtimeToDurableViolations({
            'lib/durable.dart': "export 'src/durable/store/zfa_store.dart';\n",
          });
          expect(violations, isEmpty);
        },
      );

      test(
        'a durable-tier source importing the durable barrel is not a violation',
        () {
          final violations = runtimeToDurableViolations({
            'lib/src/infrastructure/durable/jsonl_durable_storage.dart':
                "import 'package:zuraffa_core/durable.dart';\n",
          });
          expect(violations, isEmpty);
        },
      );
    });
  });
}
