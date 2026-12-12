@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

/// The web-target regression for zuraffa#2434: the FNV-1a 64-bit digest must
/// compile under dart2js.
///
/// A 64-bit integer literal (`0xcbf29ce484222325`) is a hard compile error on
/// the JavaScript target ("can't be represented exactly in JavaScript"), so a
/// Flutter Web consumer could not even build. The digest is a persisted
/// identity, so the fix must not change its value: this test compiles the
/// library for the web, runs the result when node is available, and pins the
/// web digest to the VM one.
void main() {
  const probe = <String, Object?>{
    'k': ['a', 1, null, true, 2.5],
  };

  test('the canonical digest compiles for the web target', () async {
    final dir = Directory.systemTemp.createTempSync('canonical_json_web_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final entry = File('${dir.path}/main.dart')
      ..writeAsStringSync('''
import 'package:zuraffa_core/durable.dart';

void main() {
  print(zfaCanonicalDigest({'k': ['a', 1, null, true, 2.5]}));
}
''');
    final output = File('${dir.path}/main.js');

    final compile = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'js',
      '--packages=.dart_tool/package_config.json',
      '-o',
      output.path,
      entry.path,
    ]);
    expect(
      compile.exitCode,
      0,
      reason:
          'dart2js rejected the canonical digest:\n'
          '${compile.stdout}\n${compile.stderr}',
    );

    if (!_hasNode()) return;
    final run = await Process.run('node', [output.path]);
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
    expect(
      (run.stdout as String).trim(),
      zfaCanonicalDigest(probe),
      reason: 'the web target must produce the same persisted digest as the VM',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}

/// Whether a `node` executable is available to run the compiled JS.
///
/// A missing binary throws [ProcessException] rather than returning non-zero,
/// so a host without node would fail the test for an environment gap instead of
/// skipping the JS half.
bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
