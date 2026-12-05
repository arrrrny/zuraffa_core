// `dart:io` boundary gate (ZFC-024, issue #81).
//
// The kernel is otherwise platform-agnostic; the ONE legitimate `dart:io`
// importer is the link tier (`SocketZfaLink` needs `Socket`). A blanket ban
// would be red on arrival, so this gate fails closed on any `dart:io` import
// OUTSIDE `lib/src/runtime/link/` only.
//
// Parsing is source-level and dependency-free by necessity (AGENTS.md rule 1;
// see `dependency_boundary_test.dart`).

import 'dart:io';

import 'package:test/test.dart';

/// The one directory allowed to import `dart:io`.
const String ioAllowedDir = 'lib/src/runtime/link/';

/// A `dart:io` import outside the link tier, as `path:line`.
List<String> dartIoViolations(Map<String, String> sources) {
  final violations = <String>[];
  final io = RegExp(r'''^\s*(?:import|export)\s+['"]dart:io['"]''');
  for (final entry in sources.entries) {
    if (entry.key.startsWith(ioAllowedDir)) continue;
    final lines = entry.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (io.hasMatch(lines[i])) {
        violations.add('${entry.key}:${i + 1}: dart:io outside link/');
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
    test('dart:io is imported only under the link tier', () {
      expect(
        dartIoViolations(_libSources()),
        isEmpty,
        reason: 'only lib/src/runtime/link/ may import dart:io (SocketZfaLink)',
      );
    });

    test(
      'the link tier does import dart:io (the gate is anchored, not vacuous)',
      () {
        final sources = _libSources();
        final linkImportsIo = sources.entries.any(
          (e) =>
              e.key.startsWith(ioAllowedDir) &&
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
      test('a dart:io import outside link/ is flagged', () {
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
    });
  });
}
