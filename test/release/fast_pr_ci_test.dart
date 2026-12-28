import 'dart:io';

import 'package:test/test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  String active(String source) => source
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join('\n');

  String job(String source, String id) {
    final start = RegExp(
      r'^  ' + RegExp.escape(id) + r':\s*$',
      multiLine: true,
    ).firstMatch(source);
    expect(start, isNotNull, reason: 'missing job $id');
    final rest = source.substring(start!.end);
    final next = RegExp(
      r'^  [A-Za-z_][A-Za-z0-9_]*:\s*$',
      multiLine: true,
    ).firstMatch(rest);
    return rest.substring(0, next?.start ?? rest.length);
  }

  void chmod(String path) {
    final result = Process.runSync('chmod', ['+x', path]);
    expect(result.exitCode, 0, reason: result.stderr.toString());
  }

  void git(String root, List<String> args) {
    final result = Process.runSync('git', args, workingDirectory: root);
    expect(result.exitCode, 0, reason: result.stderr.toString());
  }

  Directory fixture(String name) {
    final root = Directory.systemTemp.createTempSync(name);
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    Directory('${root.path}/scripts').createSync();
    git(root.path, ['init', '-q']);
    git(root.path, ['config', 'user.email', 'ci@example.test']);
    git(root.path, ['config', 'user.name', 'CI']);
    File('${root.path}/tracked.txt').writeAsStringSync('base\n');
    git(root.path, ['add', '-A']);
    git(root.path, ['commit', '-qm', 'base']);
    return root;
  }

  void copyScript(Directory root, String name) {
    File('${root.path}/scripts/$name')
        .writeAsBytesSync(File('scripts/$name').readAsBytesSync());
  }

  Map<String, String> adapterEnvironment(
    Map<String, String> values, {
    bool includePackageOverride = false,
  }) => {
    ...Platform.environment,
    ...values,
    if (!includePackageOverride) 'ZURAFFA_CI_PACKAGE': '',
  };

  test('local adapter uses the shared engine guard and forwards arguments', () {
    final root = fixture('zfc_local_ci_');
    copyScript(root, 'local_ci.sh');
    if (File('scripts/zci_engine.sh').existsSync()) {
      copyScript(root, 'zci_engine.sh');
    }
    final bin = Directory('${root.path}/bin')..createSync();
    final capture = '${root.path}/local-ci-args.txt';
    final version = '${root.path}/local-ci-version.txt';
    File('${bin.path}/local_ci').writeAsStringSync(r'''#!/usr/bin/env bash
printf '%s\n' "$@" > "$LOCAL_CI_CAPTURE"
printf '%s' "${ZURAFFA_CI_VERSION:-}" > "$LOCAL_CI_VERSION"
''');
    chmod('${bin.path}/local_ci');
    File('${bin.path}/dart').writeAsStringSync(r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$DART_CALLS"
case " $* " in
  *" pub global list "*) printf 'zuraffa_ci 1.5.1\n' ;;
  *" version --satisfies "*) exit 0 ;;
  *" pub global run zuraffa_ci:zci version "*) exit 0 ;;
  *" pub global run zuraffa_ci:local_ci "*)
    shift 4
    printf '%s\n' "$@" > "$LOCAL_CI_CAPTURE"
    printf '%s' "${ZURAFFA_CI_VERSION:-}" > "$LOCAL_CI_VERSION"
    ;;
esac
exit 0
''');
    chmod('${bin.path}/dart');

    final result = Process.runSync(
      'bash',
      ['scripts/local_ci.sh', '--plan', '--job', 'coverage'],
      workingDirectory: root.path,
      environment: adapterEnvironment({
        'PATH': '${bin.path}:${Platform.environment['PATH']}',
        'LOCAL_CI_CAPTURE': capture,
        'LOCAL_CI_VERSION': version,
        'DART_CALLS': '${root.path}/dart-calls.txt',
      }),
    );

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(
      File(capture).existsSync(),
      isTrue,
      reason:
          'local_ci was not execed\n'
          'stdout: ${result.stdout}\n'
          'stderr: ${result.stderr}\n'
          'dart calls: ${File('${root.path}/dart-calls.txt').existsSync() ? File('${root.path}/dart-calls.txt').readAsStringSync() : '<none>'}',
    );
    final args = File(capture).readAsLinesSync();
    final repoIndex = args.indexOf('--repo');
    expect(repoIndex, greaterThanOrEqualTo(0));
    expect(
      File(args[repoIndex + 1]).resolveSymbolicLinksSync(),
      root.resolveSymbolicLinksSync(),
    );
    expect(args, containsAll(['--plan', '--job', 'coverage']));
    expect(File(version).readAsStringSync(), '^1.5.1');
    expect(read('scripts/local_ci.sh'), contains('zci_engine_guard'));
    expect(File('scripts/zci_engine.sh').existsSync(), isTrue);
  });

  test('local adapter declares a gate budget above one step ceiling', () {
    final source = read('scripts/local_ci.sh');
    // gate-run.sh greps exactly this shape. Without it the merge gate falls
    // back to 5400s, which the changed-scope sweep outlives (issue #494).
    final match = RegExp(
      r'^# *gate-timeout: *([0-9]+)',
      multiLine: true,
    ).firstMatch(source);
    expect(
      match,
      isNotNull,
      reason: 'no "# gate-timeout:" header: gate-run.sh falls back to 5400s',
    );
    expect(int.parse(match!.group(1)!), greaterThanOrEqualTo(21600));
  });

  test(
    'local adapter raises the engine step ceiling but never overrides a caller',
    () {
      final root = fixture('zfc_local_ci_step_timeout_');
      copyScript(root, 'local_ci.sh');
      copyScript(root, 'zci_engine.sh');
      final bin = Directory('${root.path}/bin')..createSync();
      final capture = '${root.path}/local-ci-args.txt';
      File('${bin.path}/dart').writeAsStringSync(r'''#!/usr/bin/env bash
case " $* " in
  *" pub global list "*) printf 'zuraffa_ci 1.5.1\n' ;;
  *" version --satisfies "*) exit 0 ;;
  *" pub global run zuraffa_ci:zci version "*) exit 0 ;;
  *" pub global run zuraffa_ci:local_ci "*)
    shift 4
    printf '%s\n' "$@" > "$LOCAL_CI_CAPTURE"
    ;;
esac
exit 0
''');
      chmod('${bin.path}/dart');

      List<String> run(List<String> args) {
        final result = Process.runSync(
          'bash',
          ['scripts/local_ci.sh', ...args],
          workingDirectory: root.path,
          environment: adapterEnvironment({
            'PATH': '${bin.path}:${Platform.environment['PATH']}',
            'LOCAL_CI_CAPTURE': capture,
          }),
        );
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        return File(capture).readAsLinesSync();
      }

      // The bare gate (the merge task's invocation) gets the raised ceiling.
      expect(run([]), containsAll(['--step-timeout', '18000']));

      // A caller's own ceiling is the one that runs, exactly once.
      final explicit = run(['--step-timeout', '90m', '--plan']);
      expect(
        explicit.where((arg) => arg == '--step-timeout'),
        hasLength(1),
        reason: explicit.join(' '),
      );
      expect(explicit, contains('90m'));
      expect(explicit, isNot(contains('18000')));

      // A subcommand is dispatched on its first argument and keeps its parser.
      expect(
        run(['coverage', '--min', '100']),
        isNot(contains('--step-timeout')),
      );
    },
  );

  test('local adapter preserves an explicit engine checkout', () {
    final root = fixture('zfc_local_ci_package_');
    copyScript(root, 'local_ci.sh');
    final engine = Directory('${root.path}/engine')..createSync();
    File('${engine.path}/pubspec.yaml').writeAsStringSync('name: zuraffa_ci\n');
    Directory('${engine.path}/bin').createSync();
    final capture = '${root.path}/engine-args.txt';
    File('${engine.path}/bin/local_ci.dart').writeAsStringSync(
      'import \'dart:io\';\n'
      'void main(List<String> args) {\n'
      '  File(\'$capture\').writeAsStringSync(args.join(\'\\n\'));\n'
      '}\n',
    );

    final result = Process.runSync(
      'bash',
      ['scripts/local_ci.sh', '--plan', '--job', 'coverage'],
      workingDirectory: root.path,
      environment: adapterEnvironment({
        'PATH': '${root.path}/bin:${Platform.environment['PATH']}',
        'ZURAFFA_CI_PACKAGE': engine.path,
      }, includePackageOverride: true),
    );

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final args = File(capture).readAsLinesSync();
    expect(args, containsAll(['--repo', '--plan', '--job', 'coverage']));
    expect(
      File(args[args.indexOf('--repo') + 1]).resolveSymbolicLinksSync(),
      root.resolveSymbolicLinksSync(),
    );
  });

  test('coverage adapter produces one filtered suite and reuses its lcov', () {
    final root = fixture('zfc_coverage_');
    copyScript(root, 'check_coverage.sh');
    if (File('scripts/zci_engine.sh').existsSync()) {
      copyScript(root, 'zci_engine.sh');
    }
    final bin = Directory('${root.path}/bin')..createSync();
    final calls = '${root.path}/dart-calls.txt';
    File('${bin.path}/dart').writeAsStringSync(r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$DART_CALLS"
case " $* " in
  *" pub global list "*) printf 'zuraffa_ci 1.5.1\n' ;;
  *" version --satisfies "*) exit 0 ;;
  *" zuraffa_ci:zci coverage "*)
    mkdir -p coverage
    printf 'SF:lib/a.dart\nend_of_record\n' > coverage/lcov.info
    ;;
esac
exit 0
''');
    chmod('${bin.path}/dart');

    final result = Process.runSync(
      'bash',
      ['scripts/check_coverage.sh', '--min', '100'],
      workingDirectory: root.path,
      environment: adapterEnvironment({
        'PATH': '${bin.path}:${Platform.environment['PATH']}',
        'DART_CALLS': calls,
      }),
    );

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final log = File(calls).readAsStringSync();
    final coverageCalls = log
        .split('\n')
        .where((line) => line.contains('zuraffa_ci:zci coverage'))
        .toList();
    expect(coverageCalls, hasLength(1), reason: log);
    expect(coverageCalls.single, contains('--exclude-tags proof-chain'));
    expect(coverageCalls.single, contains('--batch-size 16'));
    expect(coverageCalls.single, contains('--lcov coverage/lcov.info'));
    expect(File('${root.path}/coverage/lcov.info').existsSync(), isTrue);
    final head = Process.runSync('git', [
      'rev-parse',
      'HEAD',
    ], workingDirectory: root.path).stdout.toString().trim();
    expect(
      File('${root.path}/coverage/lcov.head').readAsStringSync().trim(),
      head,
    );
  });

  test('coverage adapter refuses a missing report and preserves proof exclusion with extra tags', () {
    final root = fixture('zfc_coverage_missing_');
    copyScript(root, 'check_coverage.sh');
    copyScript(root, 'zci_engine.sh');
    final bin = Directory('${root.path}/bin')..createSync();
    final calls = '${root.path}/dart-calls.txt';
    File('${bin.path}/dart').writeAsStringSync(r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$DART_CALLS"
case " $* " in
  *" pub global list "*) printf 'zuraffa_ci 1.5.1\n' ;;
  *" version --satisfies "*) exit 0 ;;
  *" zuraffa_ci:zci coverage "*) exit "${COVERAGE_EXIT:-0}" ;;
esac
exit 0
''');
    chmod('${bin.path}/dart');

    final result = Process.runSync(
      'bash',
      ['scripts/check_coverage.sh', '--exclude-tags', 'slow'],
      workingDirectory: root.path,
      environment: adapterEnvironment({
        'PATH': '${bin.path}:${Platform.environment['PATH']}',
        'DART_CALLS': calls,
      }),
    );

    expect(
      result.exitCode,
      isNot(0),
      reason: '${result.stdout}\n${result.stderr}',
    );
    expect(result.stderr.toString(), contains('did not produce'));
    expect(File('${root.path}/coverage/lcov.head').existsSync(), isFalse);
    final log = File(calls).readAsStringSync();
    expect(log, contains('--exclude-tags proof-chain'));
    expect(log, contains('--exclude-tags slow'));
  });

  test('coverage adapter forwards an explicit proof exclusion only once', () {
    final root = fixture('zfc_coverage_duplicate_tag_');
    copyScript(root, 'check_coverage.sh');
    copyScript(root, 'zci_engine.sh');
    final bin = Directory('${root.path}/bin')..createSync();
    final calls = '${root.path}/dart-calls.txt';
    File('${bin.path}/dart').writeAsStringSync(r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$DART_CALLS"
case " $* " in
  *" pub global list "*) printf 'zuraffa_ci 1.5.1\n' ;;
  *" version --satisfies "*) exit 0 ;;
  *" zuraffa_ci:zci coverage "*)
    mkdir -p coverage
    printf 'SF:lib/a.dart\nend_of_record\n' > coverage/lcov.info
    ;;
esac
exit 0
''');
    chmod('${bin.path}/dart');

    final result = Process.runSync(
      'bash',
      [
        'scripts/check_coverage.sh',
        '--exclude-tags',
        'proof-chain',
        '--exclude-tags=slow',
      ],
      workingDirectory: root.path,
      environment: adapterEnvironment({
        'PATH': '${bin.path}:${Platform.environment['PATH']}',
        'DART_CALLS': calls,
      }),
    );

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final log = File(calls).readAsStringSync();
    expect(
      RegExp(r'--exclude-tags proof-chain( |$)').allMatches(log),
      hasLength(1),
      reason: log,
    );
    expect(log, contains('--exclude-tags slow'));
  });

  test('workflow runs the unit suite once with coverage and proof chain separately', () {
    final workflow = active(read('.github/workflows/ci.yaml'));
    final coverage = job(workflow, 'coverage');
    final proof = job(workflow, 'proof_chain');

    expect(
      RegExp('bash scripts/check_coverage.sh').allMatches(coverage),
      hasLength(1),
    );
    expect(coverage, contains('--exclude-tags proof-chain'));
    expect(coverage, contains('--lcov coverage/lcov.info'));
    expect(proof, contains('dart test -j 2 test --tags proof-chain'));
    expect(proof, isNot(contains('--coverage')));
    // The zfa CLI install rides the bounded retry: a concurrent snapshot
    // compile on the shared pub cache otherwise reds the gate (issue 499).
    expect(
      proof,
      contains(
        'bash scripts/install_pub_global.sh zuraffa_codegen 8.0.0-dev.69',
      ),
    );
    expect(proof, isNot(contains('run: dart pub global activate')));
    expect(
      RegExp(r'^  test:\s*$', multiLine: true).hasMatch(workflow),
      isFalse,
      reason: 'the duplicate plain full-suite job must be removed',
    );
  });

  test(
    'pull request mutation uses the changed slice and acceleration inputs',
    () {
      final workflow = active(read('.github/workflows/ci.yaml'));
      final mutation = job(workflow, 'mutation_pr');

      expect(mutation, contains("github.event_name == 'pull_request'"));
      expect(mutation, contains('--changed-only'));
      expect(mutation, contains('--run mutation-scope.xml'));
      // Twelve measured-mass shards, one step each: a single step carrying the
      // whole changed slice was killed at the per-step ceiling (#494).
      expect(mutation, contains('matrix:'));
      expect(
        mutation,
        contains('shard: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]'),
      );
      expect(mutation, contains('SHARD_COUNT: 12'));
      expect(mutation, contains(r'--shard "${{ matrix.shard }}/$SHARD_COUNT"'));
      expect(mutation, contains('--weights mutation-weights.txt'));
      expect(mutation, contains('name: mutation-pr-\${{ matrix.shard }}'));
      expect(mutation, contains('--engine-arg=--select-tests=imports'));
      expect(mutation, contains('--engine-arg=--fail-fast-tests'));
      expect(mutation, contains('--engine-arg=--coverage=coverage/lcov.info'));
      expect(
        mutation,
        contains('--engine-arg=--cache=.dart_tool/mutation_cache'),
      );
      expect(workflow, contains('dart run zuraffa_mutation_test'));
      expect(workflow, isNot(contains('dart run mutation_test')));
      expect(workflow, isNot(contains('--emit-changed-config')));
    },
  );

  test('non pull request certification retains the full sharded scope', () {
    final workflow = active(read('.github/workflows/ci.yaml'));
    final shards = job(workflow, 'mutation_gate_shards');
    final aggregate = job(workflow, 'mutation_gate');

    expect(workflow, contains('schedule:'));
    expect(workflow, contains('workflow_dispatch:'));
    expect(
      workflow,
      isNot(contains('full_certification')),
      reason: 'an unused input implies a fast manual mode that does not exist',
    );
    expect(shards, contains("github.event_name != 'pull_request'"));
    expect(aggregate, contains("github.event_name != 'pull_request'"));
    final scope = job(workflow, 'mutation_scope');
    expect(scope, contains("github.event_name != 'pull_request'"));
    expect(scope, contains(r'echo "sweep=true" >> "$GITHUB_OUTPUT"'));
    expect(scope, isNot(contains('mutation_scope_delta.sh')));
    expect(shards, contains('scope="mutation-scope.xml"'));
    expect(shards, isNot(contains('--changed-only')));
    expect(aggregate, contains('expected="mutation-scope.xml"'));
    expect(aggregate, contains('mutation-run.head'));
    expect(
      aggregate,
      contains('shard union does not cover what was judged exactly'),
    );
  });

  test('mutation dependencies use the published replacement versions', () {
    final pubspec = read('pubspec.yaml');
    expect(pubspec, contains('zuraffa_mutation_test: ^2.0.9'));
    expect(pubspec, contains('zuraffa_mutation_gate: ^0.20.1'));
    expect(pubspec, contains('build_runner: ^2.17.2'));
    expect(
      RegExp(r'^\s+mutation_test:', multiLine: true).hasMatch(pubspec),
      isFalse,
    );
  });

  test(
    'the standardized zuraffa_ci dart gate is wired alongside every repo gate',
    () {
      final workflow = active(read('.github/workflows/ci.yaml'));
      final gate = job(workflow, 'dart_gate');
      expect(
        gate,
        contains(
          'uses: arrrrny/zuraffa_ci/.github/workflows/reusable-dart.yml@'
          'b104cb46db9ba942a1c5b1728276f7532f0b2d0f',
        ),
      );
      expect(gate, contains('manifest-profile: kernel'));
      expect(gate, contains('test-concurrency: 2'));
      final pubspec = read('pubspec.yaml');
      expect(
        pubspec.contains('zuraffa_ci: ^1.5.12') ||
            (pubspec.contains('zuraffa_ci:') &&
                pubspec.contains('url: https://github.com/arrrrny/zuraffa_ci')),
        isTrue,
        reason: 'zuraffa_ci must be wired as a dev dependency for the gate',
      );

      // The reusable gate rides beside the repo-specific gates, never instead.
      for (final id in <String>[
        'invariants',
        'coverage',
        'proof_chain',
        'mutation_pr',
        'mutation_scope',
        'mutation_shard_plan',
        'mutation_gate_shards',
        'mutation_gate',
        'example',
        'format',
        'analyze',
        'api',
        'golden',
      ]) {
        expect(
          RegExp('^  $id:\\s*\$', multiLine: true).hasMatch(workflow),
          isTrue,
          reason: 'repo-specific gate $id must remain in ci.yaml',
        );
      }
    },
  );

  test(
    'proof-chain stays explicit: skipped by default, run by its own job',
    () {
      final config = active(read('dart_test.yaml'));
      expect(config, contains('proof-chain:'));
      expect(config, contains('skip:'));
      final proof = job(
        active(read('.github/workflows/ci.yaml')),
        'proof_chain',
      );
      expect(
        proof,
        contains('dart test -j 2 test --tags proof-chain --run-skipped'),
      );
    },
  );
}
