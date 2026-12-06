import 'dart:io';

import 'package:test/test.dart';

/// The targets `mutation-scope.xml` actually lists.
///
/// `mutation_test` 1.8.1 mutates exactly these paths: a `part` file is NOT
/// pulled in by its library entry, so a library listed without its generated
/// part leaves that part entirely unswept. That is the hole this guard closes.
///
/// Deliberately broader than `scripts/check_coverage.sh`, which excludes
/// `*.g.dart` / `*.zorphy.dart` from its measurement. That exclusion is a
/// technical necessity there — a `part of` file cannot be imported, so it can
/// only be compiled through its library — and it is NOT a statement that
/// generated code is out of bounds for the kernel: in this package the
/// generated wire codecs ARE the shipped runtime (AGENTS.md rule 5: nothing is
/// emitted at runtime), and a mutator working on text can and must reach them.
/// Do not "align" the two lists.
Set<String> scopedTargets(String manifestXml) =>
    RegExp(r'<file>([^<]+)</file>')
        .allMatches(manifestXml)
        .map((m) => m.group(1)!.trim())
        .toSet();

/// lib sources that a sweep would never mutate.
Set<String> missingFromScope({
  required Iterable<String> libFiles,
  required Set<String> scoped,
}) => libFiles.where((path) => !scoped.contains(path)).toSet();

/// Manifest entries that name nothing on disk.
Set<String> ghostTargets({
  required Set<String> scoped,
  required bool Function(String path) exists,
}) => scoped.where((path) => path.startsWith('lib/') && !exists(path)).toSet();

/// The builtin rules `mutation_test` 1.8.1 applies to every scoped file.
///
/// Only the patterns matter here: an exclude is live when it strictly covers
/// the start or the end of at least one rule match, and that test is the same
/// whatever the rule would rewrite the match into.
const List<({String pattern, bool dotAll})> builtinRulePatterns = [
  (pattern: r'>=', dotAll: false),
  (pattern: r'<=', dotAll: false),
  (pattern: r'>', dotAll: false),
  (pattern: r'<', dotAll: false),
  (pattern: r'==', dotAll: false),
  (pattern: r'!=', dotAll: false),
  (pattern: r'[\s]if[\s]*\((.*?)\)[\s]*{', dotAll: true),
  (pattern: r'&&([^&()]+?)&&', dotAll: true),
  (pattern: r'\|([^|()]+?)\|', dotAll: true),
  (pattern: r'\(([^$(]*?)&&([^$()]*?)\)', dotAll: false),
  (pattern: r'\(([^|(]*?)\|\|([^()|]*?)\)', dotAll: false),
  (pattern: r'if\s*\(([^|&\)]*?)([|&][|&])', dotAll: false),
  (pattern: r'([|&][|&])([^|&]*?)\)', dotAll: false),
  (pattern: r'([|&][|&])[\s]*?\(', dotAll: true),
  (pattern: r'([\s=\(])([1-9\.]+[0-9]+|0\.0*[1-9])', dotAll: false),
  (
    pattern:
        r'([\s][a-zA-Z]+?[^(;\s{}]*?)\s*\(([^,:;{}(]+?),([^,:;{}(]+?)\)\s*;',
    dotAll: false,
  ),
  (
    pattern: r'([\s][a-zA-Z]+?[^\(;\s{}]*?)\s*\(([^,:;{}(]+?),([^,:;{}(]+?),([^,:;{}(]+?)\)\s*;',
    dotAll: false,
  ),
  (
    pattern: r'([\s][a-zA-Z]+?[^\(;\s{}]*?)\s*\(([^,:;{}(]+?),([^,:;{}(]+?),([^,:;{}(]+?),([^,:;{}(]+?)\)\s*;',
    dotAll: false,
  ),
  (pattern: r'\+([^=])', dotAll: false),
  (pattern: r'-([^=])', dotAll: false),
  (pattern: r'\*([^=])', dotAll: false),
  (pattern: r'/([^=])', dotAll: false),
  (pattern: r'([=:>]\s*)\[([^\],]+),([^\]]+)\]', dotAll: false),
  (pattern: r'([{]\s*)([^\(;=\s}]+\([^;]+\)\s*;)', dotAll: false),
  (pattern: r'([};]\s*)([^\(;=\s}]+\([^;]+\)\s*;)', dotAll: false),
];

/// `<exclude><regex>` patterns in [manifestXml] that mask no mutant in any of
/// [scopedSources].
///
/// A mutant is masked only when the START or the END of a rule match falls
/// strictly inside the exclude's match (`start <= position < end`), which is
/// `MutationIterator._isPositionOk` in mutation_test 1.8.1. A regex that
/// matches nothing — or whose matches never strictly contain a rule-match
/// endpoint — is inert: it documents a proof the gate does not evaluate.
Set<String> inertExcludePatterns({
  required String manifestXml,
  required Map<String, String> scopedSources,
}) {
  final excludes = RegExp(r'<regex pattern="([^"]*)"(?:\s+dotAll="true")?\s*/>')
      .allMatches(manifestXml)
      .toList();
  final patterns = <String, RegExp>{};
  for (final m in excludes) {
    final xml = m.group(1)!;
    final pattern = xml
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
    patterns[pattern] = RegExp(
      pattern,
      multiLine: true,
      dotAll: m.group(0)!.contains('dotAll="true"'),
    );
  }
  final live = <String>{};
  for (final source in scopedSources.values) {
    final ruleMatches = <(int, int)>[
      for (final rule in builtinRulePatterns)
        for (final m in RegExp(
          rule.pattern,
          multiLine: true,
          dotAll: rule.dotAll,
        ).allMatches(source))
          (m.start, m.end),
    ];
    for (final entry in patterns.entries) {
      if (live.contains(entry.key)) continue;
      for (final ex in entry.value.allMatches(source)) {
        final masked = ruleMatches.any(
          (m) =>
              (ex.start <= m.$1 && m.$1 < ex.end) ||
              (ex.start <= m.$2 && m.$2 < ex.end),
        );
        if (masked) {
          live.add(entry.key);
          break;
        }
      }
    }
  }
  return patterns.keys.where((p) => !live.contains(p)).toSet();
}

void main() {
  group('mutation scope inventory (AGENTS.md, ZFC-017)', () {
    test('every lib/**/*.dart source is a mutation-scope member', () {
      final libFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.path.replaceAll(r'\', '/'))
          .toSet();
      final scoped = scopedTargets(
        File('mutation-scope.xml').readAsStringSync(),
      );

      expect(
        missingFromScope(libFiles: libFiles, scoped: scoped),
        isEmpty,
        reason:
            'AGENTS.md: every new lib/**/*.dart source must be added to '
            'mutation-scope.xml in the PR that adds it. A file missing here is '
            'never swept, so its mutants are neither killed nor reported.',
      );
    });

    test('no manifest entry is a ghost', () {
      final scoped = scopedTargets(
        File('mutation-scope.xml').readAsStringSync(),
      );
      expect(
        ghostTargets(scoped: scoped, exists: (path) => File(path).existsSync()),
        isEmpty,
        reason:
            'A target that no longer exists makes the gate pass over nothing. '
            'Delete the entry, do not leave it to rot in the manifest.',
      );
    });

    test('no <exclude><regex> is inert', () {
      final manifestXml = File('mutation-scope.xml').readAsStringSync();
      final inert = inertExcludePatterns(
        manifestXml: manifestXml,
        scopedSources: {
          for (final path in scopedTargets(manifestXml))
            if (File(path).existsSync()) path: File(path).readAsStringSync(),
        },
      );
      expect(
        inert,
        isEmpty,
        reason:
            'An <exclude><regex> that masks no mutant is a proof the gate '
            'never evaluates (the code it described changed shape). Re-prove '
            'it against the current source or delete it: '
            '${inert.join(' | ')}',
      );
    });

    group('the guard is not vacuous', () {
      test('an unlisted lib source is flagged', () {
        expect(
          missingFromScope(
            libFiles: ['lib/src/a.dart', 'lib/src/b.dart'],
            scoped: {'lib/src/a.dart'},
          ),
          {'lib/src/b.dart'},
        );
      });

      test('a generated part is not covered by its library entry', () {
        // The exact shape of the gap this guard exists for: the library is
        // listed, the part is not, and the sweep silently skips the part.
        expect(
          missingFromScope(
            libFiles: ['lib/src/a.dart', 'lib/src/a.zorphy.dart'],
            scoped: {'lib/src/a.dart'},
          ),
          {'lib/src/a.zorphy.dart'},
        );
      });

      test('a manifest entry pointing at a deleted file is flagged', () {
        expect(
          ghostTargets(
            scoped: {'lib/src/gone.dart', 'lib/src/here.dart'},
            exists: (path) => path == 'lib/src/here.dart',
          ),
          {'lib/src/gone.dart'},
        );
      });

      test('a cross-package entry is not ghost-checked against lib/', () {
        // Entries relative to this package may reach a sibling package; only
        // lib/ paths are verifiable from here.
        expect(
          ghostTargets(
            scoped: {'../other_pkg/lib/src/x.dart'},
            exists: (path) => false,
          ),
          isEmpty,
        );
      });

      test('an exclude whose text no longer exists is flagged as inert', () {
        // The exact shape of the rot this guard exists for: the seeder was
        // renumbered, the proof still names the old rotation.
        expect(
          inertExcludePatterns(
            manifestXml:
                '<mutations><exclude>'
                '<regex pattern="switch \\(seed % 10\\)"/>'
                '</exclude></mutations>',
            scopedSources: {
              'lib/a.dart':
                  'static A single({int seed = 0}) {\n'
                  '  return switch (seed % 11) { 0 => a, _ => b };\n'
                  '}\n',
            },
          ),
          {'switch \\(seed % 10\\)'},
        );
      });

      test(
        'an exclude that strictly contains a rule-match endpoint is live',
        () {
          const source =
              'static A single({int seed = 0}) {\n'
              '  return switch (seed % 11) { 0 => a, _ => b };\n'
              '}\n';
          expect(
            inertExcludePatterns(
              manifestXml:
                  '<mutations><exclude>'
                  '<regex pattern="switch \\(seed % 11\\)"/>'
                  '</exclude></mutations>',
              scopedSources: {'lib/a.dart': source},
            ),
            isEmpty,
          );
        },
      );

      test('an exclude ending exactly where the mutant ends is inert', () {
        // mutation_test masks a mutant only when its match START or END falls
        // strictly inside the exclude (start <= position < end). The void-call
        // rule ends exactly at the statement's ';', so a regex that stops at
        // that same ';' covers neither endpoint and masks nothing.
        const source = '{\n  harness.expectNotNull(loaded);\n}\n';
        expect(
          inertExcludePatterns(
            manifestXml:
                '<mutations><exclude>'
                '<regex pattern="harness\\.expectNotNull\\(loaded\\);"/>'
                '</exclude></mutations>',
            scopedSources: {'lib/a.dart': source},
          ),
          {'harness\\.expectNotNull\\(loaded\\);'},
        );
        // One character past the terminator puts the mutant's END strictly
        // inside, and the same statement is masked.
        expect(
          inertExcludePatterns(
            manifestXml:
                '<mutations><exclude>'
                '<regex pattern="harness\\.expectNotNull\\(loaded\\);\\n"/>'
                '</exclude></mutations>',
            scopedSources: {'lib/a.dart': source},
          ),
          isEmpty,
        );
      });
    });
  });
}
