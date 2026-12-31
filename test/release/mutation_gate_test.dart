import 'dart:io';

import 'package:test/test.dart';

import '../support/package_root.dart';

/// Meta-gate for `scripts/mutation_gate.sh` (ZFC-017).
///
/// The entire "100% mutant free" claim rests on this one script refusing to pass.
/// Nothing else in the repo exercised it: before this file, a regression that
/// inverted a comparison, dropped the `errors` term, or accepted a stale report
/// would have turned the gate into a rubber stamp while every CI check still
/// printed green. So each assertion drives the REAL script (bash, in a throwaway
/// git repo) against a fixture and checks the exit code AND the message — a silent
/// `exit 0` is treated as a failure of the gate, not a pass.
///
/// Fixtures are minimal but structurally faithful: the script sums `tests=` /
/// `failures=` / `errors=` across every `<testsuite>` in the xunit report,
/// requires every scoped `<file>` to appear as a `classname="…"` there (or as a
/// `0 / 0` row in the HTML report), and binds the report pair to the exact commit
/// under review through `mutation-out/mutation-run.head`.
void main() {
  final gateScript = File('${packageRoot()}/scripts/mutation_gate.sh')
      .absolute
      .path;

  late Directory repo;

  String path(String relative) => '${repo.path}/$relative';

  void write(String relative, String contents) {
    final file = File(path(relative));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
  }

  String gitRun(List<String> args) {
    final result = Process.runSync('git', args, workingDirectory: repo.path);
    return result.stdout.toString().trim();
  }

  (int, String) gate(List<String> args, {Map<String, String>? environment}) {
    final result = Process.runSync(
      'bash',
      [gateScript, ...args],
      workingDirectory: repo.path,
      environment: environment,
    );
    return (result.exitCode, '${result.stdout}\n${result.stderr}'.trim());
  }

  /// Builds `lib/a.dart` + `lib/b.dart`, a two-target manifest, a base commit, a
  /// second commit that changes `lib/a.dart`, and the report pair for HEAD.
  ///
  /// [mode] selects the report fixture; `headMarker` overrides the bound SHA.
  void setUpRepo({
    required String mode,
    bool writeReport = true,
    bool writeHtml = true,
    bool writeHeadMarker = true,
    bool manifest = true,
    String? headMarker,
  }) {
    repo = Directory.systemTemp.createTempSync('zfc_gate_');
    addTearDown(() {
      if (repo.existsSync()) repo.deleteSync(recursive: true);
    });

    gitRun(['init', '-q', '.']);
    gitRun(['config', 'user.email', 'gate@example.test']);
    gitRun(['config', 'user.name', 'gate']);

    write('lib/a.dart', 'int a() => 1;\n');
    write('lib/b.dart', 'int b() => 2;\n');
    if (manifest) {
      write(
        'mutation-scope.xml',
        '<?xml version="1.0"?>\n<mutations version="1.2">\n  <files>\n'
            '    <file>lib/a.dart</file>\n    <file>lib/b.dart</file>\n'
            '  </files>\n</mutations>\n',
      );
    }
    gitRun(['add', '-A']);
    gitRun(['commit', '-q', '-m', 'base']);

    if (mode == 'test-only') {
      // No lib diff at all: only a document changes.
      write('README.md', 'docs only\n');
    } else {
      write('lib/a.dart', 'int a() => 3;\n');
    }
    gitRun(['add', '-A']);
    gitRun(['commit', '-q', '-m', 'change']);
    final head = gitRun(['rev-parse', 'HEAD']);

    if (!writeReport) return;
    write('mutation-out/mutation-test.xunit.xml', _xunit(mode));
    if (writeHtml) {
      write('mutation-out/mutation-test-report.html', switch (mode) {
        // Every scoped source must be accounted for even when the sweep found
        // nothing mutable — that is what makes an empty report fail closed.
        // One row per file AND a newline between them: the gate's awk extracts
        // the path with a greedy `.*<a …>`, so two cells on a single line make
        // the first row invisible — which is exactly how a zero-mutant sweep
        // could otherwise hide an unswept scoped file.
        'zero' => [
          '<table>',
          '<tr><td class="FileLink"><a href="x">lib/a.dart</a>0 / 0</td></tr>',
          '<tr><td class="FileLink"><a href="x">lib/b.dart</a>0 / 0</td></tr>',
          '</table>',
        ].join('\n'),
        'zero-mutant-b' => [
          '<table>',
          '<tr><td class="FileLink"><a href="x">lib/a.dart</a>3 / 3</td></tr>',
          '<tr><td class="FileLink"><a href="x">lib/b.dart</a>0 / 0</td></tr>',
          '</table>',
        ].join('\n'),
        _ => '<table></table>\n',
      });
    }
    if (writeHeadMarker) {
      write('mutation-out/mutation-run.head', headMarker ?? head);
    }
  }

  group('the gate refuses what it must refuse', () {
    test('a lib change with no report fails closed', () {
      setUpRepo(mode: 'green', writeReport: false);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('no mutation report at'));
    });

    test('a missing HTML report fails even when the xunit exists', () {
      setUpRepo(mode: 'green', writeHtml: false);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('HTML completeness report is missing'));
    });

    test('a missing run marker fails — an unbound report proves nothing', () {
      setUpRepo(mode: 'green', writeHeadMarker: false);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('mutation run marker is missing'));
    });

    test('a report generated for another commit is rejected', () {
      setUpRepo(mode: 'green', headMarker: 'deadbeef' * 5);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('does not match HEAD'));
    });

    test('a missing scope manifest fails', () {
      setUpRepo(mode: 'green', manifest: false);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      // A missing manifest is a configuration error, not a graded failure.
      expect(code, 2, reason: out);
      expect(out, contains('no scope manifest at'));
    });

    test('a survivor fails and reports the count', () {
      setUpRepo(mode: 'survivor');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('1 mutant(s) of 4 NOT killed'));
      expect(out, contains('1 undetected, 0 blocked/timeout'));
    });

    test('a BLOCKED mutant fails too — timeouts are not kills', () {
      setUpRepo(mode: 'blocked');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('1 mutant(s) of 4 NOT killed'));
      expect(out, contains('0 undetected, 1 blocked/timeout'));
    });

    test('a scoped file missing from the report fails', () {
      setUpRepo(mode: 'missing-file');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 1, reason: out);
      expect(out, contains('does not include every scoped source file'));
      expect(out, contains('lib/b.dart'));
    });

    test('an invalid base ref is a hard error, never an empty diff', () {
      setUpRepo(mode: 'green');
      final (code, out) = gate(['--base', 'no-such-ref', '--head', 'HEAD']);
      expect(code, 2, reason: out);
      expect(out, contains('git diff no-such-ref..HEAD failed'));
    });
  });

  group('the gate passes only for the right reasons', () {
    test('a document-only change is exempt', () {
      setUpRepo(mode: 'test-only', writeReport: false);
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 0, reason: out);
      expect(out, contains('SKIPPED: diff touches no scoped files'));
    });

    test('--require-report removes the exemption', () {
      // The campaign depends on this: a row PR that changes only the manifest is
      // still swept, because `--require-report` bypasses the no-lib-change exit.
      setUpRepo(mode: 'test-only', writeReport: false);
      final (code, out) = gate([
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--require-report',
      ]);
      expect(code, 1, reason: out);
      expect(out, contains('no mutation report at'));
    });

    test('an all-killed report passes and prints the enforced count', () {
      setUpRepo(mode: 'green');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 0, reason: out);
      expect(out, contains('pass — 100% of 4 mutants killed'));
    });

    test('zero mutants is a LOUD vacuous pass, never a silent green', () {
      setUpRepo(mode: 'zero');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 0, reason: out);
      expect(
        out,
        contains(
          'the scope owns only zero-mutant files, with completeness evidence',
        ),
      );
    });

    test('a scoped source with no mutable construct is accepted via 0 / 0', () {
      setUpRepo(mode: 'zero-mutant-b');
      final (code, out) = gate(['--base', 'HEAD~1', '--head', 'HEAD']);
      expect(code, 0, reason: out);
      expect(out, contains('pass — 100% of 3 mutants killed'));
    });
  });

  group('sharded gate (unified specs/440 shape)', () {
    test('--emit-shard-config partitions the scope; union == scope', () {
      setUpRepo(mode: 'all-killed');
      final (e0, o0) = gate(['--emit-shard-config', '0/2', 'shard0.xml']);
      final (e1, o1) = gate(['--emit-shard-config', '1/2', 'shard1.xml']);
      expect(e0, 0, reason: o0);
      expect(e1, 0, reason: o1);
      final s0 = File(path('shard0.xml')).readAsStringSync();
      final s1 = File(path('shard1.xml')).readAsStringSync();
      // Two files, two shards -> one file each, and together they cover both.
      final files = '$s0\n$s1';
      expect(files, contains('<file>lib/a.dart</file>'));
      expect(files, contains('<file>lib/b.dart</file>'));
      expect(s0, isNot(contains('<file>lib/b.dart</file>')));
      expect(s1, isNot(contains('<file>lib/a.dart</file>')));
    });

    test('a shard grades the config it swept, so the other shard\'s survivor is ignored', () {
      // The supported shape after zuraffa_mutation_gate 0.6.0: the sweep writes
      // a config, the gate reads THAT config. Sorted [lib/a.dart, lib/b.dart],
      // shard 1 of 2 owns lib/b.dart (clean) while the survivor lives in
      // lib/a.dart — so grading shard 1's config must pass.
      setUpRepo(mode: 'shard-b');
      final (emitExit, emitOut) = gate([
        '--emit-shard-config',
        '1/2',
        'shard-config.xml',
      ]);
      expect(emitExit, 0, reason: emitOut);

      final (code, out) = gate([
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--report',
        'mutation-out/mutation-test.xunit.xml',
        '--scope',
        'shard-config.xml',
      ]);
      expect(code, 0, reason: out);
      expect(out, contains('pass — 100% of 1 mutants killed'));
    });

    test('a shard fails on a survivor in the config it swept', () {
      // Shard 0 of 2 owns lib/a.dart, which carries the survivor.
      setUpRepo(mode: 'shard-a');
      final (emitExit, emitOut) = gate([
        '--emit-shard-config',
        '0/2',
        'shard-config.xml',
      ]);
      expect(emitExit, 0, reason: emitOut);

      final (code, out) = gate([
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--report',
        'mutation-out/mutation-test.xunit.xml',
        '--scope',
        'shard-config.xml',
      ]);
      expect(code, 1, reason: out);
      expect(out, contains('1 mutant(s) of 3 NOT killed'));
    });

    test('grading a --shard is refused: two partitions of one scope', () {
      // The outage shape: a sweep that partitioned by measured mass and a gate
      // that re-derived a round-robin slice. The package now refuses the
      // pairing instead of grading a slice nobody swept.
      setUpRepo(mode: 'all-killed');
      final (code, out) = gate([
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--report',
        'mutation-out/mutation-test.xunit.xml',
        '--shard',
        '0/2',
      ]);
      expect(code, 2, reason: out);
      expect(out, contains('--scope <shard-config.xml>'));
    });

    test('a malformed shard spec is a hard error', () {
      setUpRepo(mode: 'all-killed');
      final (code, out) = gate(['--shard', 'x/2']);
      expect(code, 2, reason: out);
      expect(out, contains('is not a valid'));
    });
  });

  group('CI zero-mutant HTML synthesis (the real ci.yaml block)', () {
    // The synthesis step in `.github/workflows/ci.yaml` is the one piece of the
    // zero-mutant path the fixtures above never exercised — which is exactly how
    // a `printf` format split across five single-quoted args (only the first is
    // the format; the `<a>`, the `0 / 0` cells and `</tr>` are dropped) slipped
    // past 18/18 green. This drives the SHIPPED block itself against the REAL
    // gate: a shard whose scope owns only zero-mutant files must pass via its
    // synthesized `0 / 0` rows, never fail with `does not include every scoped
    // source file`. The block is extracted from `.github/workflows/ci.yaml`, so
    // the test passes only when the workflow's own synthesis is fixed — a
    // hardcoded copy would have masked the bug, which is why it is gone.
    String indentOf(String line) =>
        line.substring(0, line.length - line.trimLeft().length);

    /// Extracts the `if [ ! -f shard-out/mutation-test-report.html ]; then …
    /// fi` compound from [ciYaml] by its guard line and its closer. The block
    /// has no nested `if`/`fi`, so the first `fi` at the guard's indentation
    /// closes it; a missing anchor or an unterminated block is a hard failure,
    /// never a silent fallback to a stale copy.
    String extractHtmlSynthesisBlock(String ciYaml) {
      final lines = ciYaml.split('\n');
      const guard = 'if [ ! -f shard-out/mutation-test-report.html ]; then';
      var start = -1;
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trim() == guard) {
          start = i;
          break;
        }
      }
      expect(
        start,
        isNot(-1),
        reason: 'ci.yaml lost the zero-mutant HTML synthesis guard',
      );
      final indent = indentOf(lines[start]);
      var end = -1;
      for (var i = start + 1; i < lines.length; i++) {
        if (lines[i].trim() == 'fi' && indentOf(lines[i]) == indent) {
          end = i;
          break;
        }
      }
      expect(
        end,
        isNot(-1),
        reason: 'ci.yaml HTML synthesis block is unterminated',
      );
      return lines.sublist(start, end + 1).join('\n');
    }

    /// Runs the REAL synthesis block (extracted from `.github/workflows/ci.yaml`)
    /// against [repo] and returns the HTML it wrote. The block reads
    /// `shard-config.xml` and writes `shard-out/mutation-test-report.html` — the
    /// same paths the workflow's shard step uses, so the gate below consumes the
    /// shipped output, not a copy.
    String synthesizeZeroMutantHtml(Directory repo) {
      final ciYaml = File('.github/workflows/ci.yaml').readAsStringSync();
      final scriptFile = File(path('synth.sh'));
      scriptFile.writeAsStringSync(extractHtmlSynthesisBlock(ciYaml));
      final r = Process.runSync('bash', [
        scriptFile.path,
      ], workingDirectory: repo.path);
      expect(r.exitCode, 0, reason: r.stderr.toString());
      final html = File(path('shard-out/mutation-test-report.html'));
      expect(
        html.existsSync(),
        isTrue,
        reason: 'the real synthesis block did not write the HTML report',
      );
      return html.readAsStringSync();
    }

    test('synthesized 0 / 0 rows let a zero-mutant shard pass the gate', () {
      setUpRepo(mode: 'shard-b', writeHtml: false);
      // Mirror the real shard layout: the sweep wrote the xunit and the head
      // marker into shard-out/; the zero-mutant HTML is the piece the synthesis
      // step produces. shard-config.xml is the shard scope the workflow grades.
      Directory(path('shard-out')).createSync();
      File(path('shard-out/mutation-test.xunit.xml')).writeAsStringSync(
        File(path('mutation-out/mutation-test.xunit.xml')).readAsStringSync(),
      );
      File(path('shard-out/mutation-run.head'))
          .writeAsStringSync(gitRun(['rev-parse', 'HEAD']));
      File(path('shard-config.xml')).writeAsStringSync(
        '<?xml version="1.0"?>\n<mutations version="1.2">\n  <files>\n'
        '    <file>lib/a.dart</file>\n    <file>lib/b.dart</file>\n'
        '  </files>\n</mutations>\n',
      );

      final html = synthesizeZeroMutantHtml(repo);

      // Each scoped file gets ONE complete row on a single line — the anchor,
      // both `0 / 0` cells and the closing `</tr>`. The unfixed 5-arg printf
      // printed only the first fragment and dropped all of it, so these exact
      // rows are what fail on the unfixed workflow.
      String rowFor(String f) =>
          '<tr><td width="60%" class="FileLink"><a href="$f.html">$f</a></td>'
          '<td class="ItemReportHigh" width="10%">0 / 0</td>'
          '<td class="ItemReportHigh" width="10%">0 / 0</td></tr>\n';
      expect(html, contains(rowFor('lib/a.dart')), reason: 'lib/a.dart row');
      expect(html, contains(rowFor('lib/b.dart')), reason: 'lib/b.dart row');

      // Drive the REAL gate with the REAL invocation from ci.yaml (the shard
      // step), fed the synthesized HTML as its zero-mutant evidence.
      final (code, out) = gate([
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--report',
        'shard-out/mutation-test.xunit.xml',
        '--require-report',
        '--scope',
        'shard-config.xml',
      ]);
      expect(code, 0, reason: out);
      expect(out, contains('pass — 100% of 1 mutants killed'));
    });
  });

  group('full certification shard aggregation', () {
    void writeShard(String name, String head, List<String> files) {
      write('$name/mutation-test.xunit.xml', _xunit('all-killed'));
      write('$name/mutation-shard-files', '${files.join('\n')}\n');
      write('$name/mutation-run.head', '$head\n');
    }

    (int, String) aggregate(Directory root, String head) {
      final result = Process.runSync('dart', [
        'run',
        'zuraffa_mutation_gate:zmutation_gate',
        '--root',
        root.path,
        '--config',
        'mutation-scope.xml',
        '--aggregate-shards',
        'shard-reports',
        '--shards',
        '3',
        '--expect-head',
        head,
        '--allow-zero-mutants',
        '--zero-mutant-evidence',
        'shard-reports/mutation-shard-0/mutation-test-report.html',
      ], workingDirectory: packageRoot());
      return (result.exitCode, '${result.stdout}\n${result.stderr}'.trim());
    }

    test(
      'a missing non-empty shard fails while empty shards may be absent',
      () {
        setUpRepo(mode: 'all-killed');
        final head = gitRun(['rev-parse', 'HEAD']);
        writeShard('shard-reports/mutation-shard-0', head, ['lib/a.dart']);
        writeShard('shard-reports/mutation-shard-1', head, ['lib/b.dart']);
        write(
          'shard-reports/mutation-shard-0/mutation-test-report.html',
          '<table><tr><td class="FileLink"><a href="x">lib/a.dart</a>3 / 3</td></tr></table>\n',
        );

        final (completeCode, completeOut) = aggregate(repo, head);
        expect(completeCode, 0, reason: completeOut);

        Directory(path('shard-reports/mutation-shard-1'))
            .deleteSync(recursive: true);
        final (missingCode, missingOut) = aggregate(repo, head);
        expect(missingCode, 1, reason: missingOut);
        expect(missingOut, contains('no shard swept lib/b.dart'));
      },
    );
  });

  group('changed-only sweep mode', () {
    List<String> sweepArgs() => [
      '--changed-only',
      '--base',
      'HEAD~1',
      '--head',
      'HEAD',
      '--run',
      'mutation-scope.xml',
      '--out',
      'mutation-out/pr',
      '--engine-arg=--select-tests=imports',
      '--engine-arg=--fail-fast-tests',
      '--coverage',
      'coverage/lcov.info',
      '--engine-arg=--coverage=coverage/lcov.info',
      '--engine-arg=--cache=.dart_tool/mutation_cache',
    ];

    test('sweep mode forwards changed scope and engine arguments without report flags', () {
      setUpRepo(mode: 'all-killed');
      final head = gitRun(['rev-parse', 'HEAD']);
      write('coverage/lcov.info', 'SF:lib/a.dart\nend_of_record\n');
      write('coverage/lcov.head', '$head\n');
      write(
        'fake-bin/dart',
        '#!/usr/bin/env bash\nprintf \'%s\\n\' "\$@" > "\$CAPTURE_FILE"\n',
      );
      Process.runSync('chmod', ['+x', path('fake-bin/dart')]);
      final capture = path('captured-args.txt');

      final (code, out) = gate(
        sweepArgs(),
        environment: {
          'PATH': '${path('fake-bin')}:${Platform.environment['PATH']}',
          'CAPTURE_FILE': capture,
        },
      );

      expect(code, 0, reason: out);
      final args = File(capture).readAsLinesSync();
      expect(
        args,
        containsAll(['run', 'zuraffa_mutation_gate:zmutation_gate']),
      );
      expect(
        args,
        containsAll(['--changed-only', '--run', 'mutation-scope.xml']),
      );
      expect(args, containsAll(['--out', 'mutation-out/pr']));
      expect(args, contains('--engine-arg=--select-tests=imports'));
      expect(args, contains('--engine-arg=--fail-fast-tests'));
      expect(args, isNot(contains('--coverage')));
      expect(args, contains('--engine-arg=--coverage=coverage/lcov.info'));
      expect(args, contains('--engine-arg=--cache=.dart_tool/mutation_cache'));
      expect(args, contains('--require-cover'));
      expect(args, isNot(contains('--report')));
      expect(args, isNot(contains('--require-report')));
      expect(args, isNot(contains('--head-marker')));
    });

    test('a fresh head marker is required even when coverage is supplied by engine args', () {
      setUpRepo(mode: 'all-killed');
      write('coverage/lcov.info', 'SF:lib/a.dart\nend_of_record\n');
      write('coverage/lcov.head', 'deadbeef\n');

      final (code, out) = gate([
        '--changed-only',
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--run',
        'mutation-scope.xml',
        '--engine-arg=--coverage=coverage/lcov.info',
        '--list-scope',
      ]);

      expect(code, isNot(0), reason: out);
      expect(out, contains('coverage evidence does not match HEAD'));
    });

    test('stale coverage evidence fails before the engine starts', () {
      setUpRepo(mode: 'all-killed');
      write('coverage/lcov.info', 'SF:lib/a.dart\nend_of_record\n');
      write('coverage/lcov.head', 'deadbeef\n');
      write('fake-bin/dart', '#!/usr/bin/env bash\ntouch "\$CAPTURE_FILE"\n');
      Process.runSync('chmod', ['+x', path('fake-bin/dart')]);
      final capture = path('captured-args.txt');

      final (code, out) = gate(
        sweepArgs(),
        environment: {
          'PATH': '${path('fake-bin')}:${Platform.environment['PATH']}',
          'CAPTURE_FILE': capture,
        },
      );

      expect(code, isNot(0));
      expect(out, contains('coverage evidence does not match HEAD'));
      expect(File(capture).existsSync(), isFalse);
    });

    test('a stale report cannot satisfy a sweep that writes no new report', () {
      setUpRepo(mode: 'all-killed');
      final head = gitRun(['rev-parse', 'HEAD']);
      write('coverage/lcov.info', 'SF:lib/a.dart\nend_of_record\n');
      write('coverage/lcov.head', '$head\n');
      write('mutation-out/pr/mutation-test.xunit.xml', _xunit('all-killed'));
      write(
        'mutation-out/pr/mutation-test-report.html',
        '<table><tr><td class="FileLink"><a href="x">lib/a.dart</a>0 / 0</td></tr></table>\n',
      );
      write('fake-bin/dart', '#!/usr/bin/env bash\nexit 0\n');
      Process.runSync('chmod', ['+x', path('fake-bin/dart')]);

      final (code, out) = gate(
        sweepArgs(),
        environment: {
          'PATH': '${path('fake-bin')}:${Platform.environment['PATH']}',
        },
      );

      expect(code, isNot(0), reason: out);
      expect(out, contains('refusing to grade a stale'));
    });

    test('the real gate lists only the changed scoped source', () {
      setUpRepo(mode: 'all-killed');
      final (code, out) = gate([
        '--changed-only',
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--list-scope',
      ]);
      expect(code, 0, reason: out);
      expect(out, contains('lib/a.dart'));
      expect(out, isNot(contains('lib/b.dart')));
    });

    test('a changed slice is partitioned by measured mass, not file count', () {
      setUpRepo(mode: 'all-killed');
      write('lib/c.dart', 'int c() => 3;\n');
      write(
        'mutation-scope.xml',
        '<?xml version="1.0"?>\n<mutations version="1.2">\n  <files>\n'
            '    <file>lib/a.dart</file>\n    <file>lib/b.dart</file>\n'
            '    <file>lib/c.dart</file>\n  </files>\n</mutations>\n',
      );
      write(
        'mutation-weights.txt',
        'lib/a.dart 416\nlib/b.dart 158\nlib/c.dart 18\n',
      );
      write('lib/a.dart', 'int a() => 30;\n');
      write('lib/b.dart', 'int b() => 20;\n');
      write('lib/c.dart', 'int c() => 10;\n');
      gitRun(['add', '-A']);
      gitRun(['commit', '-q', '-m', 'change three scoped files']);

      final (code0, out0) = gate([
        '--changed-only',
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--shard',
        '0/2',
        '--weights',
        'mutation-weights.txt',
        '--emit-shard-config',
        '0/2',
        'shard0.xml',
      ]);
      expect(code0, 0, reason: out0);
      final (code1, out1) = gate([
        '--changed-only',
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--shard',
        '1/2',
        '--weights',
        'mutation-weights.txt',
        '--emit-shard-config',
        '1/2',
        'shard1.xml',
      ]);
      expect(code1, 0, reason: out1);

      // 416-mutant source owns shard 0 alone; the 158 + 18 sources share shard 1.
      // A count-based partition would instead put a.dart + c.dart together.
      final s0 = File(path('shard0.xml')).readAsStringSync();
      final s1 = File(path('shard1.xml')).readAsStringSync();
      expect(s0, contains('<file>lib/a.dart</file>'));
      expect(s0, isNot(contains('<file>lib/b.dart</file>')));
      expect(s0, isNot(contains('<file>lib/c.dart</file>')));
      expect(s1, contains('<file>lib/b.dart</file>'));
      expect(s1, contains('<file>lib/c.dart</file>'));
      expect(s1, isNot(contains('<file>lib/a.dart</file>')));
    });

    test('a no-scope diff is an explicit skip', () {
      setUpRepo(mode: 'test-only', writeReport: false);
      final (code, out) = gate([
        '--changed-only',
        '--base',
        'HEAD~1',
        '--head',
        'HEAD',
        '--list-scope',
      ]);
      expect(code, 0, reason: out);
      expect(out, contains('SKIPPED'));
    });

    test('an invalid base fails closed in sweep mode', () {
      setUpRepo(mode: 'all-killed');
      final (code, out) = gate([
        '--changed-only',
        '--base',
        'no-such-ref',
        '--head',
        'HEAD',
        '--list-scope',
      ]);
      expect(code, 2, reason: out);
      expect(out, contains('git diff'));
    });
  });
}

String _xunit(String mode) {
  if (mode == 'zero') {
    return '<testsuites>\n  <testsuite name="x" tests="0" failures="0" '
        'errors="0"/>\n</testsuites>\n';
  }
  String suite(String cls, int tests, int failures, int errors) =>
      '  <testsuite name="$cls" tests="$tests" failures="$failures" '
      'errors="$errors">\n'
      '${List.generate(tests, (i) => '    <testcase name="m$i" classname="$cls"/>').join('\n')}\n'
      '  </testsuite>\n';
  const a = 'lib/a.dart';
  const b = 'lib/b.dart';
  return switch (mode) {
    'survivor' =>
      '<testsuites>\n${suite(a, 3, 1, 0)}${suite(b, 1, 0, 0)}</testsuites>\n',
    'blocked' =>
      '<testsuites>\n${suite(a, 3, 0, 1)}${suite(b, 1, 0, 0)}</testsuites>\n',
    'missing-file' => '<testsuites>\n${suite(a, 3, 0, 0)}</testsuites>\n',
    'zero-mutant-b' => '<testsuites>\n${suite(a, 3, 0, 0)}</testsuites>\n',
    // Shard-scoped reports: a real shard sweep only mutates its own files, so
    // its xunit contains only that file's suite.
    'shard-a' => '<testsuites>\n${suite(a, 3, 1, 0)}</testsuites>\n',
    'shard-b' => '<testsuites>\n${suite(b, 1, 0, 0)}</testsuites>\n',
    _ =>
      '<testsuites>\n${suite(a, 3, 0, 0)}${suite(b, 1, 0, 0)}</testsuites>\n',
  };
}
