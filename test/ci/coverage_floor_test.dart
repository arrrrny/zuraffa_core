import 'dart:io';

import 'package:test/test.dart';

/// TDD coverage for the `--floor-file` plumbing in `scripts/check_coverage.sh`.
///
/// The real coverage engine (`zuraffa_ci`) runs the full suite under coverage
/// and is far too slow for a unit test, so these cases drive the REAL script
/// with a stub engine through the script's existing `ZURAFFA_CI_PACKAGE`
/// escape hatch. The stub mirrors the engine contract (`coverage --min N
/// --lcov PATH` → exit 0 when canned coverage >= min, else 1) and writes a
/// non-empty lcov, so every assertion exercises the script's own floor-file
/// parsing, validation and ratchet-up logic — not a reimplementation of it.
///
/// The workflow keeps `--min 100` as a hard floor; the file can only raise it.
final String _stubZci = '''
import 'dart:io';

void main(List<String> args) {
  var min = 0.0;
  var lcov = 'coverage/lcov.info';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--min' && i + 1 < args.length) {
      min = double.parse(args[i + 1]);
      i++;
    } else if (args[i] == '--lcov' && i + 1 < args.length) {
      lcov = args[i + 1];
      i++;
    }
  }
  final canned = double.parse(Platform.environment['CANNED_COVERAGE'] ?? '100');
  File(lcov).parent.createSync(recursive: true);
  File(lcov).writeAsStringSync('stub lcov');
  exit(canned < min ? 1 : 0);
}
''';

Directory _repoRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync() &&
        File('${dir.path}/scripts/check_coverage.sh').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('repo root not found from ${Directory.current.path}');
    }
    dir = parent;
  }
}

void main() {
  late Directory root;
  late Directory work;
  late Directory fakePkg;
  late File emptyManifest;
  var caseId = 0;

  setUpAll(() {
    root = _repoRoot();
    work = Directory.systemTemp.createTempSync('coverage_floor_test_');
    emptyManifest = File('${work.path}/empty-exceptions.txt')
      ..writeAsStringSync('');
    fakePkg = Directory('${work.path}/fakeci')..createSync(recursive: true);
    File('${fakePkg.path}/pubspec.yaml').writeAsStringSync(
      'name: fakeci\nenvironment:\n  sdk: ">=3.0.0 <4.0.0"\n',
    );
    Directory('${fakePkg.path}/bin').createSync(recursive: true);
    File('${fakePkg.path}/bin/zci.dart').writeAsStringSync(_stubZci);
  });

  tearDownAll(() {
    if (work.existsSync()) work.deleteSync(recursive: true);
  });

  /// Runs the real script with a stub engine. `floorContent == null` means the
  /// floor file does not exist at all (the missing-file case). Writes are
  /// synchronous and each case gets its own floor/lcov so no case can observe
  /// another's files.
  int runScript({required String? floorContent, required double canned}) {
    final id = caseId++;
    final floorFile = File('${work.path}/floor_$id.txt');
    final lcov = File('${work.path}/lcov_$id.info');
    if (floorContent == null) {
      if (floorFile.existsSync()) floorFile.deleteSync();
    } else {
      floorFile.writeAsStringSync(floorContent);
    }
    if (lcov.existsSync()) lcov.deleteSync();

    final result = Process.runSync(
      'bash',
      [
        'scripts/check_coverage.sh',
        '--min',
        '100',
        '--floor-file',
        floorFile.path,
        '--lcov',
        lcov.path,
        '--exclude-tags',
        'proof-chain',
        // The stub engine writes a placeholder lcov, not a measurement of this
        // repo: the two-pass dead-code exemption filter correctly rejects it
        // when the repo-level manifest is non-empty, so keep this floor-file
        // test hermetic and single-pass with an empty manifest.
        '--dead-code-exceptions',
        emptyManifest.path,
      ],
      workingDirectory: root.path,
      environment: {
        ...Platform.environment,
        'ZURAFFA_CI_PACKAGE': fakePkg.path,
        'CANNED_COVERAGE': '$canned',
      },
    );
    return result.exitCode;
  }

  group('check_coverage.sh --floor-file', () {
    test('control: floor 100 with engine at 100 passes', () {
      expect(runScript(floorContent: '100', canned: 100), equals(0));
    });

    test('floor 101 ratchets the gate up: engine at 100 must fail', () {
      expect(runScript(floorContent: '101', canned: 100), isNot(equals(0)));
    });

    test('missing floor file fails closed', () {
      expect(runScript(floorContent: null, canned: 100), isNot(equals(0)));
    });

    test('invalid floor content fails closed', () {
      expect(
        runScript(floorContent: 'not-a-number\n', canned: 100),
        isNot(equals(0)),
      );
    });

    test('floor 99 never lowers the workflow hard floor of 100: engine at 99 fails', () {
      expect(runScript(floorContent: '99', canned: 99), isNot(equals(0)));
    });

    test('comment header above the value is tolerated', () {
      expect(
        runScript(floorContent: '# coverage floor\n100\n', canned: 100),
        equals(0),
      );
    });
  });
}
