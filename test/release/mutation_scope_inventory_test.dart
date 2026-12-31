import 'dart:io';

import 'package:test/test.dart';

/// The raw `<file>` entries of [manifestXml], in document order, trimmed and
/// NOT deduplicated.
///
/// The duplicate guard must read these, not the scope: `scopedTargets` returns
/// a `Set`, so a duplicated `<file>` entry collapses before `duplicateTargets`
/// can count it and the guard stays vacuous on a real manifest — a duplicated
/// entry would sweep the same file twice, hiding rot behind the first listing.
List<String> rawFileEntries(String manifestXml) =>
    RegExp(r'<file>([^<]+)</file>')
        .allMatches(manifestXml)
        .map((m) => m.group(1)!.trim())
        .toList();

/// The targets `mutation-scope.xml` actually lists.
///
/// `mutation_test` 1.8.1 mutates exactly these paths, and a `part` file is NOT
/// pulled in by its library entry — so the scope must name every hand-written
/// source it intends to sweep, and it must name no generated part it does not.
///
/// The scope is the hand-written half of `lib/` only. Generated
/// `*.zorphy.dart` parts are emitted by the `zorphy` builder from the same
/// descriptors that emit their contract suite, so mutating them measures the
/// generator, not the kernel, and every equivalent mutant in generated
/// boilerplate would cost a hand-written exclusion proof. They are covered
/// instead by `test/contracts/<path>_zorphy_contract_test.dart`, one suite per
/// part, paired 1:1 here.
///
/// `scripts/check_coverage.sh` excludes the same parts for a different reason
/// (a `part of` file can only be compiled through its library). Both lists end
/// up excluding `*.zorphy.dart`, and the pairing below is what keeps that from
/// meaning "untested".
///
/// This is the deduped view, for the checks that want a set. The duplicate
/// guard reads `rawFileEntries` instead — a Set cannot show duplicates.
Set<String> scopedTargets(String manifestXml) =>
    rawFileEntries(manifestXml).toSet();

/// A generated Zorphy part, emitted as a `build_to: source` part.
bool isGeneratedPart(String path) => path.endsWith('.zorphy.dart');

/// lib sources that a sweep would never mutate.
Set<String> missingFromScope({
  required Iterable<String> libFiles,
  required Set<String> scoped,
}) => libFiles.where((path) => !scoped.contains(path)).toSet();

/// Generated parts that leaked back into the mutation scope.
///
/// A part in scope is worse than a missing hand-written file: its mutant set is
/// generated boilerplate, so the gate would report survivors no kernel test can
/// kill.
Set<String> partsInScope({required Set<String> scoped}) =>
    scoped.where(isGeneratedPart).toSet();

/// The contract suite a generated part must be paired with.
///
/// `lib/src/<a>/<b>.zorphy.dart` -> `test/contracts/src/<a>/<b>_zorphy_contract_test.dart`,
/// which is the path `zorphy:zorphy_contract_test` writes for that library.
String contractSuitePath(String partPath) =>
    'test/contracts/'
    '${partPath.substring('lib/'.length, partPath.length - '.zorphy.dart'.length)}'
    '_zorphy_contract_test.dart';

/// Generated parts whose paired contract suite is missing or empty.
///
/// An empty suite is the same hole as a missing one: `dart test` reports green
/// while nothing asserts the part's `==` / `hashCode` / `copyWith` / wire codec.
Set<String> partsWithoutContract({
  required Iterable<String> parts,
  required bool Function(String path) hasNonEmptySuite,
}) => parts.where((path) => !hasNonEmptySuite(contractSuitePath(path))).toSet();

/// Contract suites that no generated part justifies (renamed or deleted parts).
Set<String> orphanContractSuites({
  required Iterable<String> suites,
  required Iterable<String> parts,
}) {
  final expected = parts.map(contractSuitePath).toSet();
  return suites.where((path) => !expected.contains(path)).toSet();
}

/// Manifest entries that name nothing on disk.
Set<String> ghostTargets({
  required Set<String> scoped,
  required bool Function(String path) exists,
}) => scoped.where((path) => path.startsWith('lib/') && !exists(path)).toSet();

/// Manifest entries listed more than once. A duplicate sweeps the same file
/// twice and can hide rot behind the first listing, so the inventory flags it.
Set<String> duplicateTargets(Iterable<String> scoped) {
  final counts = <String, int>{};
  for (final path in scoped) {
    counts[path] = (counts[path] ?? 0) + 1;
  }
  return counts.entries
      .where((entry) => entry.value > 1)
      .map((entry) => entry.key)
      .toSet();
}

/// Manifest entries that are empty or whitespace-only — a blank `<file>`
/// element is a phantom that parses as an empty target.
Set<String> blankTargets(Iterable<String> scoped) =>
    scoped.where((path) => path.trim().isEmpty).toSet();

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
    test(
      'every hand-written lib/**/*.dart source is a mutation-scope member',
      () {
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
          missingFromScope(
            libFiles: libFiles.where((path) => !isGeneratedPart(path)),
            scoped: scoped,
          ),
          isEmpty,
          reason:
              'AGENTS.md: every new hand-written lib/**/*.dart source must be '
              'added to mutation-scope.xml in the PR that adds it. A file missing '
              'here is never swept, so its mutants are neither killed nor '
              'reported.',
        );
      },
    );

    test('there is no exempt registry — 100% of hand-written sources is the floor', () {
      // Zorphy and zuraffa_codegen carry a declared-unswept registry because they
      // are mid-migration (AGENTS.md rule 12 there: the backlog only shrinks).
      // This package finished the migration, so the strict form of that rule
      // applies: a registry would be a way to un-cover a file, and it must never
      // exist. Adding one is a regression, not a convenience.
      const candidates = <String>[
        'mutation-scope-exempt.txt',
        'mutation-sweep-backlog.txt',
      ];
      final present = <String>[
        for (final path in candidates)
          if (File(path).existsSync()) path,
      ];

      expect(
        present,
        isEmpty,
        reason:
            'AGENTS.md: every hand-written lib/**/*.dart source belongs to '
            'mutation-scope.xml. A registry here means a file stopped being '
            'graded; promote it back into the manifest instead.',
      );
    });

    test('no generated .zorphy.dart part is a mutation-scope member', () {
      final scoped = scopedTargets(
        File('mutation-scope.xml').readAsStringSync(),
      );

      expect(
        partsInScope(scoped: scoped),
        isEmpty,
        reason:
            'Generated parts are emitted by the zorphy builder, so their '
            'mutants measure the generator, not the kernel. Cover each part '
            'with test/contracts/<path>_zorphy_contract_test.dart instead of '
            'sweeping it.',
      );
    });

    test('every generated part is paired with a non-empty contract suite', () {
      final parts =
          Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .map((file) => file.path.replaceAll(r'\', '/'))
              .where(isGeneratedPart)
              .toList()
            ..sort();

      expect(
        parts,
        isNotEmpty,
        reason:
            'No generated part found: either the build_runner output moved or '
            'the zorphy:zorphy_contract_test builder stopped running.',
      );

      expect(
        partsWithoutContract(
          parts: parts,
          hasNonEmptySuite: (path) =>
              File(path).existsSync() &&
              File(path).readAsStringSync().contains('void main('),
        ),
        isEmpty,
        reason:
            'A part outside mutation scope is only covered by its emitted '
            'contract suite. Re-run build_runner or restore the suite.',
      );
    });

    test('no contract suite is orphaned by a renamed or deleted part', () {
      final parts = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => file.path.replaceAll(r'\', '/'))
          .where(isGeneratedPart);

      final suites = Directory('test/contracts').existsSync()
          ? Directory('test/contracts')
                .listSync(recursive: true)
                .whereType<File>()
                .map((file) => file.path.replaceAll(r'\', '/'))
          : const <String>[];

      expect(
        orphanContractSuites(suites: suites, parts: parts),
        isEmpty,
        reason:
            'A contract suite with no source part asserts a shape that no '
            'longer exists. Delete it (build_runner --delete-conflicting-'
            'outputs does not remove renamed outputs).',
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

    test('no manifest entry is duplicated or blank', () {
      final manifestXml = File('mutation-scope.xml').readAsStringSync();
      final scoped = scopedTargets(manifestXml);
      expect(
        duplicateTargets(rawFileEntries(manifestXml)),
        isEmpty,
        reason:
            'a duplicated <file> entry sweeps the same file twice and can '
            'hide rot behind the first listing — read the RAW entries, since '
            'scopedTargets() dedups them and the guard would be vacuous',
      );
      expect(
        blankTargets(scoped),
        isEmpty,
        reason: 'a blank or whitespace-only <file> element is a phantom target',
      );
    });

    group('the duplicate/blank guard is not vacuous', () {
      test('a duplicated manifest entry is flagged', () {
        expect(duplicateTargets(['lib/a.dart', 'lib/a.dart', 'lib/b.dart']), {
          'lib/a.dart',
        });
      });

      test('a duplicated <file> entry is flagged through the manifest path', () {
        // The manifest guard must see the raw entries: scopedTargets() returns
        // a Set, so a duplicate collapses before duplicateTargets can count it.
        // Through the Set path this fails — that is the vacuity being fixed.
        const manifestXml = '''
          <mutations>
            <file>lib/a.dart</file>
            <file>lib/a.dart</file>
          </mutations>
        ''';
        expect(
          duplicateTargets(rawFileEntries(manifestXml)),
          {'lib/a.dart'},
          reason:
              'a duplicated <file> entry must be flagged through the '
              'manifest path — if it passes only when fed a List, the guard '
              'is vacuous on a real manifest',
        );
      });

      test('a blank manifest entry is flagged', () {
        expect(blankTargets(['lib/a.dart', '   ', 'lib/b.dart']), {'   '});
      });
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

      test('a part named in the scope is flagged', () {
        expect(
          partsInScope(scoped: {'lib/src/a.dart', 'lib/src/a.zorphy.dart'}),
          {'lib/src/a.zorphy.dart'},
        );
      });

      test('a part whose contract suite is missing is flagged', () {
        expect(
          partsWithoutContract(
            parts: ['lib/src/a.zorphy.dart', 'lib/src/b.zorphy.dart'],
            hasNonEmptySuite: (path) =>
                path == contractSuitePath('lib/src/a.zorphy.dart'),
          ),
          {'lib/src/b.zorphy.dart'},
        );
        expect(
          contractSuitePath('lib/src/a.zorphy.dart'),
          'test/contracts/src/a_zorphy_contract_test.dart',
        );
      });

      test('a contract suite with no source part is flagged', () {
        expect(
          orphanContractSuites(
            suites: [
              contractSuitePath('lib/src/a.zorphy.dart'),
              'test/contracts/src/gone_zorphy_contract_test.dart',
            ],
            parts: ['lib/src/a.zorphy.dart'],
          ),
          {'test/contracts/src/gone_zorphy_contract_test.dart'},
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
