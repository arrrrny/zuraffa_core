import 'dart:io';

import 'package:test/test.dart';

/// Meta-gate for `scripts/install_pub_global.sh` (zuraffa_core#499).
///
/// The step this script replaces is one line — `dart pub global activate
/// zuraffa_codegen` at the pinned version — and it went red on a host where up
/// to four agents share one pub cache: a concurrent snapshot compile consumed
/// the temp file the JIT snapshot compile renames into place, so the activation
/// exited 66 with `PathNotFoundException: … zfa.dart-3.14.0.snapshot.incremental.temp`
/// and `Cannot rename file to '… zfa.dart-3.14.0.snapshot'` even though the
/// step's own last line was `Built zuraffa_codegen:zfa.` (zuraffa_core#499).
///
/// The fixture `dart` below replays exactly that failure on its first
/// invocation and succeeds afterwards, so the assertion is behavioural: a
/// retry must turn the race into a green step, while a persistent failure must
/// still surface with its own exit code instead of being retried into a lie.
void main() {
  final script = File('scripts/install_pub_global.sh').absolute.path;

  /// A `dart` stand-in: records every call and fails the first `FAIL_FIRST`
  /// ones with the shared-pub-cache snapshot race from the issue.
  const dartStub = r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$DART_CALLS"
count=$(wc -l < "$DART_CALLS" | tr -d ' ')
if [ "$count" -le "${FAIL_FIRST:-0}" ]; then
  echo 'PathNotFoundException: Cannot open file /home/agent/.pub-cache/global_packages/zuraffa_codegen/bin/tmpWWNJTF/zfa.dart-3.14.0.snapshot.incremental.temp (OS Error: No such file or directory, errno = 2)' >&2
  echo "Cannot rename file to '/home/agent/.pub-cache/global_packages/zuraffa_codegen/bin/zfa.dart-3.14.0.snapshot'" >&2
  exit 66
fi
exit 0
''';

  late Directory fixture;

  String path(String relative) => '${fixture.path}/$relative';

  List<String> calls() {
    final file = File(path('dart-calls.txt'));
    if (!file.existsSync()) return const <String>[];
    return file
        .readAsLinesSync()
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  /// Writes the fixture: an executable `dart` stand-in on `PATH` plus the
  /// directory its call log lives in.
  String install() {
    fixture = Directory.systemTemp.createTempSync('zfc_install_pub_global_');
    addTearDown(() {
      if (fixture.existsSync()) fixture.deleteSync(recursive: true);
    });
    final bin = Directory(path('bin'))..createSync(recursive: true);
    final dart = File('${bin.path}/dart')..writeAsStringSync(dartStub);
    final chmod = Process.runSync('chmod', ['+x', dart.path]);
    expect(
      chmod.exitCode,
      0,
      reason: 'the fixture dart must be executable:\n${chmod.stderr}',
    );
    return bin.path;
  }

  ProcessResult run(
    String binPath,
    List<String> args, {
    Map<String, String> extraEnv = const <String, String>{},
  }) => Process.runSync(
    'bash',
    [script, ...args],
    environment: <String, String>{
      'PATH': '$binPath:${Platform.environment['PATH'] ?? ''}',
      'DART_CALLS': path('dart-calls.txt'),
      // No test waits on the real back-off.
      'PUB_GLOBAL_RETRY_DELAY_SECONDS': '0',
      // Pin the default so an exported value cannot flip the budget tests.
      'PUB_GLOBAL_ATTEMPTS': '',
      ...extraEnv,
    },
  );

  group('usage contract', () {
    test('the script is executable', () {
      final mode = FileStat.statSync(script).mode;
      // 0x40 is 0o100 — the owner execute bit alone.
      expect(mode & 0x40, isNot(0), reason: 'expected the owner execute bit');
    });

    test('no package fails closed with exit 2', () {
      final result = Process.runSync('bash', <String>[script]);
      expect(result.exitCode, 2);
      expect(result.stderr.toString(), contains('usage'));
    });
  });

  group('activation', () {
    test('a clean activation runs once and forwards the pin', () {
      final bin = install();
      final result = run(bin, ['zuraffa_codegen', '8.0.0-dev.56']);

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(calls(), <String>[
        'pub global activate zuraffa_codegen 8.0.0-dev.56',
      ]);
    });

    test('the version is optional', () {
      final bin = install();
      final result = run(bin, ['zuraffa_codegen']);

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(calls(), <String>['pub global activate zuraffa_codegen']);
    });

    test('the shared-cache snapshot race is retried to success', () {
      final bin = install();
      final result = run(
        bin,
        ['zuraffa_codegen', '8.0.0-dev.56'],
        extraEnv: {'FAIL_FIRST': '1'},
      );

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(calls(), <String>[
        'pub global activate zuraffa_codegen 8.0.0-dev.56',
        'pub global activate zuraffa_codegen 8.0.0-dev.56',
      ], reason: 'the race must cost exactly one retry, not a reinstall loop');
      expect(result.stderr.toString(), contains('retrying'));
    });

    test('a persistent failure keeps its own exit code', () {
      final bin = install();
      final result = run(
        bin,
        ['zuraffa_codegen', '8.0.0-dev.56'],
        extraEnv: {'FAIL_FIRST': '99'},
      );

      expect(result.exitCode, 66);
      expect(calls(), hasLength(3), reason: 'the default attempt budget');
      expect(result.stderr.toString(), contains('failed after 3 attempts'));
    });

    test('the attempt budget is configurable', () {
      final bin = install();
      final result = run(
        bin,
        ['zuraffa_codegen', '8.0.0-dev.56'],
        extraEnv: {'FAIL_FIRST': '99', 'PUB_GLOBAL_ATTEMPTS': '2'},
      );

      expect(result.exitCode, 66);
      expect(calls(), hasLength(2));
    });

    test('an invalid attempt budget fails closed', () {
      final bin = install();
      final result = run(
        bin,
        ['zuraffa_codegen'],
        extraEnv: {'PUB_GLOBAL_ATTEMPTS': 'zero'},
      );

      expect(result.exitCode, 2);
      expect(calls(), isEmpty);
      expect(result.stderr.toString(), contains('PUB_GLOBAL_ATTEMPTS'));
    });

    test('an invalid retry delay fails closed', () {
      final bin = install();
      final result = run(
        bin,
        ['zuraffa_codegen'],
        extraEnv: {'PUB_GLOBAL_RETRY_DELAY_SECONDS': 'abc'},
      );

      expect(result.exitCode, 2);
      expect(calls(), isEmpty);
      expect(
        result.stderr.toString(),
        contains('PUB_GLOBAL_RETRY_DELAY_SECONDS'),
      );
    });
  });
}
