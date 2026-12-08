import 'dart:io';

import 'package:test/test.dart';

/// The committed partition table must describe the committed scope.
///
/// `mutation-weights.txt` is the mutant mass each scoped file contributes, and
/// `--emit-shard-config` fills slices from it. Nothing about that is
/// self-correcting in a way a human would notice: a file added to `mutation-scope.xml`
/// without a row here sweeps with mass **0**, so it lands in whichever slice has
/// room — usually the last — and the shard that owns it is the one that finishes
/// last. A table row for a file no longer in the scope is dead weight that makes
/// the partition look balanced while it is not.
///
/// This is the census check, cheap: it reads two text files. Re-measure with
/// `bash scripts/mutation_gate.sh --measure-weights mutation-weights.txt`.
void main() {
  group('mutation-weights.txt describes exactly the scope', () {
    test('every scoped file has a measured mass, and every row names a scoped file', () {
      final scope = File('mutation-scope.xml');
      final weights = File('mutation-weights.txt');
      expect(
        scope.existsSync(),
        isTrue,
        reason: 'mutation-scope.xml is missing',
      );
      expect(
        weights.existsSync(),
        isTrue,
        reason:
            'mutation-weights.txt is missing — the shards partition by it, and '
            'without it they fall back to file counts',
      );

      final scoped = _entries(scope.readAsStringSync(), 'file');
      expect(scoped, isNotEmpty, reason: 'the scope lists no files');

      final table = parseWeightsTable(weights.readAsStringSync());
      expect(table, isNotEmpty, reason: 'the weights table lists no rows');

      final unmeasured = scoped.where(
        (String path) => !table.containsKey(path),
      );
      expect(
        unmeasured,
        isEmpty,
        reason:
            'these scoped files sweep with mass 0 (re-measure the table):\n'
            '${unmeasured.join('\n')}',
      );

      final stale = table.keys.where((String path) => !scoped.contains(path));
      expect(
        stale,
        isEmpty,
        reason:
            'these table rows name files the scope no longer judges (re-measure '
            'the table):\n${stale.join('\n')}',
      );
    });

    test('a non-numeric mass fails closed instead of reading as 0', () {
      // The shape a hand-edited or half-written table takes. `int.tryParse`
      // returning null and becoming 0 partitions that file as massless, and
      // "massless" is indistinguishable from "measured, and it does not mutate"
      // — so the imbalance the table exists to prevent comes back silently.
      expect(
        () => parseWeightsTable('lib/src/a.dart n/a\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('non-numeric mass'),
          ),
        ),
      );
    });

    test('a row with no mass at all fails closed', () {
      expect(
        () => parseWeightsTable('lib/src/a.dart\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('is not "<path> <count>"'),
          ),
        ),
      );
    });
  });

  group('the parser reads the producer, not a format of our own', () {
    /// The exact text `zuraffa_mutation_gate`'s `MutationWeights.encode` writes:
    /// two comment lines, then one `<path> <count>` row per scoped file. The
    /// fixture below is that shape rather than bare rows, because a parser that
    /// only ever sees bare rows is untested against what the producer emits —
    /// the two `#` lines would be scheduled as phantom mass-0 files (issue #130).
    const producer =
        '# Mutant-mass weights for zmutation_gate\n'
        '# <repo-relative path> <mutant count>\n'
        'lib/src/a.dart 27\n'
        'lib/src/b.dart 0\n';

    test("the producer's header lines are comments, never rows", () {
      expect(parseWeightsTable(producer), {
        'lib/src/a.dart': 27,
        'lib/src/b.dart': 0,
      });
    });

    test('the committed table parses as the producer writes it', () {
      final committed = File('mutation-weights.txt').readAsStringSync();
      expect(
        committed.split('\n').take(2),
        [
          '# Mutant-mass weights for zmutation_gate',
          '# <repo-relative path> <mutant count>',
        ],
        reason: 'the header moved; the parser below is pinned to the producer',
      );
      expect(parseWeightsTable(committed), isNotEmpty);
    });
  });
}

/// Parses a weights table: `#` comments and blank lines are skipped, every other
/// row MUST be `<path> <count>`.
///
/// A malformed row throws rather than reading as mass 0 (issue #130): a silent 0
/// puts that file in whichever slice has room, which is the imbalance this table
/// exists to prevent, and it fails the gate nowhere. The producer's own header is
/// comments by construction — `# Mutant-mass weights for zmutation_gate` and
/// `# <repo-relative path> <mutant count>` — so it is skipped before the rule
/// below applies.
Map<String, int> parseWeightsTable(String source) {
  final table = <String, int>{};
  final lines = source.split('\n');
  for (var index = 0; index < lines.length; index++) {
    final row = lines[index].trim();
    if (row.isEmpty || row.startsWith('#')) continue;
    final parts = row.split(RegExp(r'\s+'));
    if (parts.length != 2) {
      throw FormatException(
        'weights line ${index + 1} is not "<path> <count>": $row',
      );
    }
    final count = int.tryParse(parts[1]);
    if (count == null || count < 0) {
      throw FormatException(
        'weights line ${index + 1} has a non-numeric mass: $row',
      );
    }
    table[parts[0]] = count;
  }
  return table;
}

/// The text of every `<tag>…</tag>` in [xml], trimmed.
List<String> _entries(String xml, String tag) {
  final matches = RegExp('<$tag>([^<]*)</$tag>').allMatches(xml);
  return matches.map((RegExpMatch m) => m.group(1)!.trim()).toList()..sort();
}
