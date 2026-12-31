import 'dart:io';

import 'package:test/test.dart';

/// Regression for #805: a fresh checkout must satisfy
/// `dart pub get --enforce-lockfile` at the repo root.
///
/// The root resolver includes `./example` (a first-class package built and run
/// by the ZFC-018 CI job), so a clean checkout needs a committed
/// `example/pubspec.lock`; without it the command exits non-zero with
/// "Cannot do `--enforce-lockfile` without an existing `pubspec.lock`.".
///
/// The test clones the repo at HEAD into a throwaway directory and runs the
/// real command there, so it proves the committed tree (a fresh clone) and
/// leaves the working tree under test untouched.
Directory _repoRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync() &&
        File('${dir.path}/example/pubspec.yaml').existsSync()) {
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
  late Directory clone;

  setUp(() async {
    final root = _repoRoot();
    clone = await Directory.systemTemp.createTemp('issue805_clone_');
    final result = await Process.run('git', [
      'clone',
      '--quiet',
      root.path,
      clone.path,
    ]);
    expect(result.exitCode, 0, reason: 'git clone failed: ${result.stderr}');
  });

  tearDown(() async {
    if (clone.existsSync()) await clone.delete(recursive: true);
  });

  test('a fresh clone passes `dart pub get --enforce-lockfile`', () async {
    final result = await Process.run(Platform.resolvedExecutable, [
      'pub',
      'get',
      '--enforce-lockfile',
    ], workingDirectory: clone.path);
    expect(
      result.exitCode,
      0,
      reason:
          'dart pub get --enforce-lockfile failed in a fresh clone:\n'
          '${result.stdout}${result.stderr}',
    );
  });

  test('example/pubspec.lock is committed', () async {
    final result = await Process.run('git', [
      'ls-files',
      '--error-unmatch',
      'example/pubspec.lock',
    ], workingDirectory: clone.path);
    expect(
      result.exitCode,
      0,
      reason:
          'example/pubspec.lock is not tracked in the fresh clone '
          '(the .gitignore exclusion was not removed):\n${result.stderr}',
    );
  });
}
