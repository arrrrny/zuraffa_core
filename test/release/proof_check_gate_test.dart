// The kernel's proof-chain gate (zuraffa_core#426, zuraffa_core#439).
//
// `zfa proof check` is the fleet's boundary-rule authority: it is what grades
// every generated consumer, so the kernel that defines those ports must run it
// too. The kernel-aware auditor now classifies the kernel's ports, framework
// base templates and value accessors correctly
// (zuraffa_codegen#1183/#1186), so the gate is absolute: ZERO findings.
//
// The bounded migration window this gate used to carry
// (`.zfa/proof_allowlist.json`) is RETIRED (zuraffa_core#439). A finding that
// comes back is fixed at its source or reported upstream, never suppressed:
// the gate asserts the allowlist file stays gone.
//
// The check runs the real CLI, never a re-implementation: a local copy of the
// rules is free to drift from the auditor the fleet actually grades with.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The retired migration window, relative to the package root.
const String allowlistPath = '.zfa/proof_allowlist.json';

/// The zfa executable, or null when it is not installed.
///
/// A lane shell has a minimal PATH and sources no rc, so the pub-cache bin
/// directory is probed directly: `dart pub global activate` installs there
/// without putting it on PATH.
String? resolveZfa() {
  final configured = Platform.environment['ZFA_BIN'];
  if (configured != null && configured.isNotEmpty) return configured;
  final names = Platform.isWindows
      ? const <String>['zfa.bat', 'zfa.exe']
      : const <String>['zfa'];
  // Windows has no HOME by default and splits PATH on ';', not ':'.
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  final path = Platform.environment['PATH'];
  final dirs = <String>[
    if (home != null && home.isNotEmpty) p.join(home, '.pub-cache', 'bin'),
    if (path != null) ...path.split(Platform.isWindows ? ';' : ':'),
  ];
  for (final dir in dirs) {
    for (final name in names) {
      final candidate = p.join(dir, name);
      if (File(candidate).existsSync()) return candidate;
    }
  }
  return null;
}

/// One finding of a `zfa proof check --json` report.
final class ProofFinding {
  const ProofFinding({
    required this.code,
    required this.path,
    required this.message,
  });

  final String code;
  final String path;
  final String message;

  String get key => '$code|$path|$message';
}

/// The findings of the `zfa proof check --json` report in [stdout].
List<ProofFinding> parseProofReport(String stdout) {
  final Object? decoded;
  try {
    decoded = jsonDecode(stdout);
  } on FormatException catch (error) {
    throw FormatException(
      'zfa proof check printed no JSON report: '
      '${error.message}\n$stdout',
    );
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('zfa proof check printed no JSON object');
  }
  final diagnostics = decoded['diagnostics'];
  if (diagnostics is! List<Object?>) {
    throw const FormatException(
      'zfa proof check report carries no "diagnostics" list',
    );
  }
  return <ProofFinding>[
    for (final diagnostic in diagnostics)
      if (diagnostic is Map<String, Object?>)
        ProofFinding(
          code: '${diagnostic['code']}',
          path: '${diagnostic['filePath']}',
          message: '${diagnostic['message']}',
        )
      else
        throw const FormatException(
          'zfa proof check report carries a malformed diagnostic',
        ),
  ];
}

void main() {
  test('the retired proof allowlist stays gone', () {
    expect(
      File(allowlistPath).existsSync(),
      isFalse,
      reason:
          'the migration window closed in zuraffa_core#439: the kernel-aware '
          'auditor reports no findings on this tree, so there is nothing to '
          'exempt. Fix a new finding at its source or report it upstream; '
          'never reintroduce a suppression list.',
    );
  });

  group('zfa proof check on the kernel tree', () {
    test(
      'the kernel tree reports zero findings',
      () async {
        final zfa = resolveZfa();
        if (zfa == null) {
          fail(
            'the zfa CLI is not installed: run '
            '`dart pub global activate zuraffa_codegen <the version CI pins>` '
            '(or set ZFA_BIN)',
          );
        }
        final result =
            await Process.run(
              zfa,
              <String>['proof', 'check', '--json'],
              // A .bat launcher is a shell script, not an executable.
              runInShell: Platform.isWindows,
            ).timeout(
              const Duration(minutes: 10),
              onTimeout: () => throw TimeoutException(
                'zfa proof check did not finish within 10 minutes',
              ),
            );
        final stdout = '${result.stdout}';
        expect(
          result.exitCode,
          0,
          reason:
              'zfa proof check must succeed: a non-zero exit with no '
              'diagnostics is not a clean tree',
        );
        final findings = parseProofReport(stdout);
        expect(
          findings.map((finding) => finding.key),
          isEmpty,
          reason:
              'zfa proof check reported findings on the kernel tree. Fix them '
              'at their source, or report them upstream (zuraffa_codegen): '
              'there is no allowlist to suppress them.',
        );
      },
      timeout: const Timeout(Duration(minutes: 12)),
      tags: 'proof-chain',
    );
  });
}
