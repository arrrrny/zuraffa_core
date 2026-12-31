// `dart:io` boundary gate (ZFC-024, issue #81).
//
// The kernel is otherwise platform-agnostic. The link tier
// (`SocketZfaLink` needs `Socket`) and the platform-bound core DI/durable tier
// (the regenerated bootstrap wires real FileWal/Sqlite storage and therefore
// imports `dart:io` + `package:sqlite3` — zuraffa_codegen#1958/#1970,
// zuraffa_core#591) may import `dart:io`. That core tier is platform-bound by
// an explicit recorded decision, matching the umbrella — not a silent widening;
// the process-owner provider is VM-only by that same decision, deriving
// `<host>-<pid>-<bootId>` (zuraffa_core#827, which needs `dart:io`) inside
// the allowed DI tier. A blanket ban would be red on
// arrival, so this gate fails closed on any `dart:io` import OUTSIDE the allowed
// tiers only.
//
// Parsing is source-level and dependency-free by necessity (AGENTS.md rule 1;
// see `dependency_boundary_test.dart`).

import 'dart:io';

import 'package:test/test.dart';

/// The link tier, kept as its own anchor so the "gate is not vacuous" checks
/// still prove the original `SocketZfaLink` importer is present.
const String linkTierDir = 'lib/src/runtime/link/';

/// Directories allowed to import `dart:io`.
///
/// `lib/src/runtime/link/` — the platform-free link tier.
/// `lib/src/di/`, `lib/src/infrastructure/durable/` and `lib/src/persistence/`
/// — the platform-bound core DI/durable/storage tier
/// (zuraffa_codegen#1958/#1970, zuraffa_core#591, zuraffa_core#604): the
/// generated bootstrap opens real FileWal/Sqlite storage, which needs
/// `dart:io` and `package:sqlite3`, and the Layer-3 file_wal persistence tier
/// ships a real `dart:io` WAL driver (`persistence_factory.dart` documents
/// `lib/src/persistence/persistent_rows.dart` as such). Recorded architecture
/// decision, not a silent widening.
const Set<String> ioAllowedDirs = <String>{
  linkTierDir,
  'lib/src/di/',
  'lib/src/infrastructure/durable/',
  'lib/src/persistence/',
};

/// A `dart:io` import outside the allowed tiers, as `path:line`.
List<String> dartIoViolations(Map<String, String> sources) {
  final violations = <String>[];
  final io = RegExp(r'''^\s*(?:import|export)\s+['"]dart:io['"]''');
  for (final entry in sources.entries) {
    if (ioAllowedDirs.any((d) => entry.key.startsWith(d))) continue;
    final lines = entry.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (io.hasMatch(lines[i])) {
        violations.add('${entry.key}:${i + 1}: dart:io outside allowed tiers');
      }
    }
  }
  return violations;
}

Map<String, String> _libSources() => {
  for (final entity in Directory('lib').listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart'))
      entity.path.replaceAll(r'\', '/'): entity.readAsStringSync(),
};

void main() {
  group('dart:io boundary (ZFC-024, issue #81)', () {
    test('dart:io is imported only under the allowed tiers', () {
      expect(
        dartIoViolations(_libSources()),
        isEmpty,
        reason:
            'only the link tier and the platform-bound core DI/durable tier '
            'may import dart:io',
      );
    });

    test(
      'the link tier does import dart:io (the gate is anchored, not vacuous)',
      () {
        final sources = _libSources();
        final linkImportsIo = sources.entries.any(
          (e) =>
              e.key.startsWith(linkTierDir) &&
              RegExp(
                r'''^\s*import\s+['"]dart:io['"]''',
                multiLine: true,
              ).hasMatch(e.value),
        );
        expect(
          linkImportsIo,
          isTrue,
          reason: 'SocketZfaLink must import dart:io',
        );
      },
    );

    group('the gate is not vacuous', () {
      test('a dart:io import outside the allowed tiers is flagged', () {
        final violations = dartIoViolations({
          'lib/src/durable/store/x.dart': "import 'dart:io';\n",
        });
        expect(violations, hasLength(1));
      });

      test('a dart:io import inside link/ is allowed', () {
        final violations = dartIoViolations({
          'lib/src/runtime/link/zfa_link.dart': "import 'dart:io';\n",
        });
        expect(violations, isEmpty);
      });

      test('a dart:io import inside the core DI/durable tier is allowed', () {
        final violations = dartIoViolations({
          'lib/src/infrastructure/durable/sqlite_durable_storage.dart':
              "import 'dart:io';\n",
          'lib/src/di/zuraffa_bootstrap.dart': "import 'dart:io';\n",
        });
        expect(violations, isEmpty);
      });
    });
  });
}
