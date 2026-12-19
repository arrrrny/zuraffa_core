// The kernel's proof-chain gate (zuraffa_core#426).
//
// `zfa proof check` is the fleet's boundary-rule authority: it is what grades
// every generated consumer, so the kernel that defines those ports must run it
// too. The kernel cannot be clean today: the rule grades getters, statics,
// framework base templates and capability ports whose shape is the contract
// itself. That gap is tracked upstream (the zuraffa_codegen issue named by
// every allowlist entry), and this gate is the bounded migration window:
//
//  * one entry per finding, each NAMED (code + path + message), DATED and
//    REASONED (classified by a pattern declared once in the `patterns` map),
//    with a tracking issue;
//  * a finding outside the list fails the gate, so the kernel cannot regress;
//  * an entry that matches no finding fails too, so the list cannot rot into a
//    blanket suppression;
//  * ZFA000 (a file that does not parse) and ZFA014 (an `// ignore:` comment)
//    are never suppressible: they are unproven claims, not kernel-scoped
//    exemptions.
//
// The check runs the real CLI, never a re-implementation: a local copy of the
// rules is free to drift from the auditor the fleet actually grades with.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The committed migration window, relative to the package root.
const String allowlistPath = '.zfa/proof_allowlist.json';

/// Codes an allowlist entry may never carry.
///
/// ZFA000 is a syntax error: nothing can be exempted from parsing. ZFA014 is an
/// `// ignore:` suppression: allowlisting one would let a lint be silenced AND
/// exempted, the double suppression the rule exists to stop.
const Set<String> neverSuppressible = <String>{'ZFA000', 'ZFA014'};

/// One allowlisted finding: the exact finding it exempts plus the paperwork
/// that makes the exemption reviewable.
final class ProofAllowlistEntry {
  const ProofAllowlistEntry({
    required this.code,
    required this.path,
    required this.message,
    required this.pattern,
    required this.tracking,
    required this.recorded,
  });

  final String code;
  final String path;
  final String message;

  /// The shared reason this exemption is classified by.
  ///
  /// The pattern's text lives once in the allowlist's top-level `patterns`
  /// map, and its name is validated against the finding's return type, so an
  /// entry cannot paste a template that does not describe its member.
  final String pattern;
  final String tracking;
  final String recorded;

  /// The identity of the finding this entry exempts.
  String get key => '$code|$path|$message';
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

/// Parses and validates the allowlist in [text].
///
/// Throws a [FormatException] naming the offending entry and field: a malformed
/// entry is a hole in the gate, never a silently skipped line.
List<ProofAllowlistEntry> parseAllowlist(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (error) {
    throw FormatException('$allowlistPath is not valid JSON: ${error.message}');
  }
  if (decoded is! Map<String, Object?>) {
    throw FormatException('$allowlistPath must be a JSON object');
  }
  final rawPatterns = decoded['patterns'];
  if (rawPatterns is! Map<String, Object?>) {
    throw FormatException('$allowlistPath declares no "patterns" map');
  }
  final patterns = <String, String>{};
  for (final entry in rawPatterns.entries) {
    final name = entry.key;
    final description = entry.value;
    if (!RegExp(r'^[a-z][a-z0-9]*(-[a-z0-9]+)*$').hasMatch(name)) {
      throw FormatException(
        '$allowlistPath pattern "$name" is not a kebab-case name',
      );
    }
    if (description is! String || description.trim().length < 20) {
      throw FormatException(
        '$allowlistPath pattern "$name" has no description: a label is not '
        'a reason',
      );
    }
    patterns[name] = description;
  }
  final rawEntries = decoded['entries'];
  if (rawEntries is! List<Object?>) {
    throw FormatException('$allowlistPath declares no "entries" list');
  }
  final entries = <ProofAllowlistEntry>[];
  final seen = <String>{};
  for (var index = 0; index < rawEntries.length; index++) {
    final raw = rawEntries[index];
    if (raw is! Map<String, Object?>) {
      throw FormatException('$allowlistPath entry $index is not an object');
    }
    String field(String name) {
      final value = raw[name];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException(
          '$allowlistPath entry $index is missing a non-empty "$name"',
        );
      }
      return value;
    }

    final code = field('code');
    if (!RegExp(r'^ZFA\d{3}$').hasMatch(code)) {
      throw FormatException(
        '$allowlistPath entry $index has an unknown code "$code"',
      );
    }
    if (neverSuppressible.contains(code)) {
      throw FormatException(
        '$allowlistPath entry $index tries to suppress $code, which is never '
        'suppressible',
      );
    }
    final path = field('path');
    if (!path.startsWith('lib/') || p.split(path).contains('..')) {
      throw FormatException(
        '$allowlistPath entry $index names "$path", not a lib/ source',
      );
    }
    final message = field('message');
    final pattern = field('pattern');
    if (!patterns.containsKey(pattern)) {
      throw FormatException(
        '$allowlistPath entry $index classifies itself as "$pattern", which '
        'the "patterns" map does not declare',
      );
    }
    _validatePattern(
      index: index,
      code: code,
      message: message,
      pattern: pattern,
    );
    final tracking = field('tracking');
    if (!RegExp(r'^arrrrny/[A-Za-z0-9_.-]+#\d+$').hasMatch(tracking)) {
      throw FormatException(
        '$allowlistPath entry $index tracks "$tracking", not owner/repo#N',
      );
    }
    final recorded = field('recorded');
    final parsed = DateTime.tryParse(recorded);
    if (parsed == null || recorded != _isoDate(parsed)) {
      throw FormatException(
        '$allowlistPath entry $index recorded "$recorded", not a YYYY-MM-DD '
        'date',
      );
    }
    final entry = ProofAllowlistEntry(
      code: code,
      path: path,
      message: message,
      pattern: pattern,
      tracking: tracking,
      recorded: recorded,
    );
    if (!seen.add(entry.key)) {
      throw FormatException(
        '$allowlistPath entry $index duplicates another entry for '
        '${entry.key}',
      );
    }
    entries.add(entry);
  }
  return entries;
}

/// Refuses a [pattern] that does not describe the finding it classifies.
///
/// A pattern's name is a claim ("value accessor", "already a Result", "no
/// value"), and the finding's own message carries the return type it was
/// reported for. A claim that contradicts that type is a pasted template, not
/// a reason, so the gate refuses it instead of trusting the author.
void _validatePattern({
  required int index,
  required String code,
  required String message,
  required String pattern,
}) {
  String refuse(String claim) => throw FormatException(
    '$allowlistPath entry $index classifies "$message" as "$pattern", '
    'which claims $claim',
  );
  if (code == 'ZFA002') {
    if (pattern != 'kernel-internal-provider') {
      refuse('a kernel-internal provider, the only pattern a $code takes');
    }
    return;
  }
  if (pattern == 'kernel-internal-provider') {
    refuse('a kernel-internal provider, which a $code finding is not');
  }
  final member = RegExp(r'^(\w+)\.(\w+) must take ZfaContext last')
      .firstMatch(message);
  final found = RegExp(r'\(found "(.*)"\)$').firstMatch(message)?.group(1);
  if (pattern == 'value-accessor') {
    if (found == null ||
        found.contains('Result<') ||
        found == 'void' ||
        found == 'Future<void>' ||
        found.startsWith('Stream<') ||
        found.startsWith('ZfaSignal<')) {
      refuse('a plain value');
    }
  } else if (pattern == 'typed-result') {
    if (found == null || !found.contains('Result<')) {
      refuse('an already-typed Result');
    }
  } else if (pattern == 'no-value') {
    if (found != 'void' && found != 'Future<void>') refuse('no value');
  } else if (pattern == 'stream-accessor') {
    if (found == null || !found.startsWith('Stream<')) refuse('a Stream');
  } else if (pattern == 'reactive-accessor') {
    if (found == null || !found.startsWith('ZfaSignal<')) {
      refuse('a ZfaSignal');
    }
  } else if (pattern == 'use-case-entry-point') {
    if (member == null || !member.group(1)!.endsWith('UseCase')) {
      refuse('a UseCase entry point');
    }
  } else if (pattern == 'graph-factory') {
    if (member == null ||
        (member.group(2) != 'buildTask' && member.group(2) != 'toUseCase')) {
      refuse('buildTask() or toUseCase()');
    }
  }
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// How [findings] and [entries] disagree, as two explicit lists.
///
/// Matching is by multiset, not by set: a finding reported twice needs two
/// entries, so one entry can never silently exempt two occurrences.
({List<String> uncovered, List<String> stale}) compareAllowlist({
  required Iterable<ProofFinding> findings,
  required Iterable<ProofAllowlistEntry> entries,
}) {
  final findingCounts = <String, int>{};
  for (final finding in findings) {
    findingCounts.update(finding.key, (n) => n + 1, ifAbsent: () => 1);
  }
  final entryCounts = <String, int>{};
  for (final entry in entries) {
    entryCounts.update(entry.key, (n) => n + 1, ifAbsent: () => 1);
  }
  final uncovered = <String>[
    for (final entry in findingCounts.entries)
      for (var i = entryCounts[entry.key] ?? 0; i < entry.value; i++) entry.key,
  ];
  final stale = <String>[
    for (final entry in entryCounts.entries)
      for (var i = findingCounts[entry.key] ?? 0; i < entry.value; i++)
        entry.key,
  ];
  return (uncovered: uncovered, stale: stale);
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
  group('proof allowlist is reviewable', () {
    Map<String, Object?> allowlist(List<Object?> entries) => <String, Object?>{
      'patterns': <String, Object?>{
        'value-accessor':
            'The kernel port is a value accessor, not a boundary.',
        'typed-result': 'The kernel port already answers a typed Result.',
        'kernel-internal-provider':
            'The kernel provider lives beside its '
            'port.',
      },
      'entries': entries,
    };

    Map<String, Object?> entry({
      String code = 'ZFA006',
      String message = 'X.y must take ZfaContext last (found "int")',
      String pattern = 'value-accessor',
      String tracking = 'arrrrny/zuraffa_codegen#1',
      String recorded = '2026-12-19',
    }) => <String, Object?>{
      'code': code,
      'path': 'lib/src/x.dart',
      'message': message,
      'pattern': pattern,
      'tracking': tracking,
      'recorded': recorded,
    };

    test('the committed allowlist parses and every entry is complete', () {
      final entries = parseAllowlist(File(allowlistPath).readAsStringSync());
      expect(entries, isNotEmpty);
      expect(
        entries.map((entry) => entry.tracking).toSet(),
        isNotEmpty,
        reason: 'every exemption must point at the issue that retires it',
      );
    });

    test('an unpatterned entry is refused', () {
      final raw = entry()..remove('pattern');
      expect(
        () => parseAllowlist(jsonEncode(allowlist(<Object?>[raw]))),
        throwsA(isA<FormatException>()),
      );
    });

    test('a pattern the map does not declare is refused', () {
      expect(
        () => parseAllowlist(
          jsonEncode(allowlist(<Object?>[entry(pattern: 'pasted-template')])),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a pattern that contradicts the return type is refused', () {
      expect(
        () => parseAllowlist(
          jsonEncode(allowlist(<Object?>[entry(pattern: 'typed-result')])),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a provider pattern on a ZFA006 finding is refused', () {
      expect(
        () => parseAllowlist(
          jsonEncode(
            allowlist(<Object?>[entry(pattern: 'kernel-internal-provider')]),
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('an undated entry is refused', () {
      expect(
        () => parseAllowlist(
          jsonEncode(allowlist(<Object?>[entry(recorded: 'yesterday')])),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('an ignore-suppression entry is refused', () {
      expect(
        () => parseAllowlist(
          jsonEncode(
            allowlist(<Object?>[
              entry(code: 'ZFA014', message: '// ignore: unused_element'),
            ]),
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a duplicated entry is refused', () {
      final raw = entry();
      expect(
        () => parseAllowlist(jsonEncode(allowlist(<Object?>[raw, raw]))),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('allowlist matching', () {
    const entry = ProofAllowlistEntry(
      code: 'ZFA006',
      path: 'lib/src/a.dart',
      message: 'A.b must take ZfaContext last',
      pattern: 'value-accessor',
      tracking: 'arrrrny/zuraffa_codegen#1',
      recorded: '2026-12-19',
    );
    const finding = ProofFinding(
      code: 'ZFA006',
      path: 'lib/src/a.dart',
      message: 'A.b must take ZfaContext last',
    );

    test('a matched pair disagrees about nothing', () {
      final diff = compareAllowlist(
        findings: <ProofFinding>[finding],
        entries: <ProofAllowlistEntry>[entry],
      );
      expect(diff.uncovered, isEmpty);
      expect(diff.stale, isEmpty);
    });

    test('a second occurrence needs a second entry', () {
      final diff = compareAllowlist(
        findings: <ProofFinding>[finding, finding],
        entries: <ProofAllowlistEntry>[entry],
      );
      expect(diff.uncovered, <String>[finding.key]);
      expect(diff.stale, isEmpty);
    });

    test('a surplus entry is stale even when its finding is covered', () {
      final diff = compareAllowlist(
        findings: <ProofFinding>[finding],
        entries: <ProofAllowlistEntry>[entry, entry],
      );
      expect(diff.uncovered, isEmpty);
      expect(diff.stale, <String>[entry.key]);
    });

    test('an entry matching no finding is stale', () {
      final diff = compareAllowlist(
        findings: const <ProofFinding>[],
        entries: <ProofAllowlistEntry>[entry],
      );
      expect(diff.uncovered, isEmpty);
      expect(diff.stale, <String>[entry.key]);
    });
  });

  group('zfa proof check on the kernel tree', () {
    test(
      'the finding set is exactly the allowlisted set',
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
        final findings = parseProofReport(stdout);
        final entries = parseAllowlist(File(allowlistPath).readAsStringSync());
        final diff = compareAllowlist(findings: findings, entries: entries);
        expect(
          diff.uncovered,
          isEmpty,
          reason:
              'these proof findings are not in $allowlistPath: fix them, or '
              'add a named, dated, reasoned and tracked entry:\n'
              '${diff.uncovered.join('\n')}',
        );
        expect(
          diff.stale,
          isEmpty,
          reason:
              'these $allowlistPath entries match no finding any more: '
              'delete them so the window cannot rot into a blanket '
              'suppression:\n${diff.stale.join('\n')}',
        );
      },
      timeout: const Timeout(Duration(minutes: 12)),
      tags: 'proof-chain',
    );
  });
}
