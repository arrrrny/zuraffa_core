import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Meta-gate for `scripts/ci_failure_triage.sh` (ZFC-017).
///
/// The script's promise is the one thing nobody watches: "this issue closes
/// itself the first time the workflow goes green on the branch again". Nothing
/// exercised that clause, so it rotted silently — the recovery query was written
/// as
///
///     gh run list … --json createdAt,url --jq --arg at "$at" '.[] | …'
///
/// and `--arg` is a **jq** flag, not a `gh` one. Real gh answers
/// `unknown command "at" for "gh run list"` and exits 1; the script's
/// `2>/dev/null || true` turned that into an empty result, so every recovered
/// `ci-failure` issue stayed open forever however green the branch went
/// (zuraffa_core#134 was still open 90 minutes after `CI Gate` went green on
/// `master` at run 48002106166, and a stale record keeps a real one invisible).
///
/// So the fixture `gh` below answers the subcommands the script may use and
/// **rejects any flag real gh does not define for that subcommand** — that
/// rejection is the assertion. A future query that invents a flag fails here
/// instead of looking like "nothing recovered yet".
///
/// Fixtures are minimal but structurally faithful: gh's own `--json` output (a
/// JSON array, newest run first) filtered through real `jq` exactly as gh
/// filters it, and the open `ci-failure` issues the close pass reads — one whose
/// marker precedes a successful run, one whose marker does not.
void main() {
  final script = File('scripts/ci_failure_triage.sh').absolute.path;

  /// The run `CI Gate` really completed green at, after the failing run the
  /// triage filed zuraffa_core#134 from.
  const greenRunUrl =
      'https://github.com/arrrrny/zuraffa_core/actions/runs/48002106166';

  /// The first line of every body this script files — the handle it closes by.
  String marker({required String at, String workflow = 'CI Gate'}) =>
      '<!-- ci-triage key=640d21fbe654b633 workflow=$workflow branch=master '
      'run=47998749953 at=$at -->';

  /// A gh stand-in: it answers `run list`, `issue list`, `issue close`,
  /// `issue create`, `label create` and `api`, and it refuses every flag real
  /// gh does not define for the subcommand it was handed.
  const ghStub = r'''#!/usr/bin/env bash
# Fixture `gh` for test/release/ci_failure_triage_test.dart — never a real one.
set -uo pipefail

fixture="${TRIAGE_FIXTURE:?TRIAGE_FIXTURE must name the fixture directory}"
printf '%s\n' "$*" >> "$fixture/calls.log"

# gh's documented flags for the subcommands this script is allowed to use
# (`gh <subcommand> --help`). Keep the list honest: a flag added here that gh
# does not define re-opens the hole this fixture exists to close.
flags_for() {
  case "$1" in
    "run list")
      echo "--all -a --branch -b --commit -c --created --event -e --jq -q"
      echo "--json --limit -L --status -s --template -t --user -u --workflow -w"
      echo "--repo -R"
      ;;
    "issue list")
      echo "--assignee -a --author -A --label -l --limit -L --milestone -m"
      echo "--search -S --state -s --jq -q --json --template -t --web -w"
      echo "--repo -R"
      ;;
    "issue close")
      echo "--comment -c --reason -r --repo -R"
      ;;
    "issue create")
      echo "--assignee -a --body -b --body-file -F --label -l --milestone -m"
      echo "--project -p --recover --template -t --title -T --web --repo -R"
      ;;
    "label create")
      echo "--color --description --force --repo -R"
      ;;
    "api")
      echo "--jq -q --method -X --paginate --slurp -s --input -i --template -t"
      echo "--cache --header -H --field -f --repo -R"
      ;;
    *)
      return 1
      ;;
  esac
}

value_of() {
  local want="$1" prev="" arg
  shift
  for arg in "$@"; do
    case "$arg" in
      "$want"=*) printf '%s' "${arg#*=}"; return 0 ;;
    esac
    if [ "$prev" = "$want" ]; then
      printf '%s' "$arg"
      return 0
    fi
    prev="$arg"
  done
  return 1
}

through_jq() {
  local expr
  if expr="$(value_of --jq "$@" || value_of -q "$@")"; then
    jq -r "$expr"
  else
    cat
  fi
}

sub=""
case "${1:-}" in
  run|issue|label)
    sub="${1:-} ${2:-}"
    shift 2 || exit 1
    ;;
  api)
    sub="api"
    shift || exit 1
    ;;
  *)
    echo "gh: unknown command: ${1:-}" >&2
    exit 1
    ;;
esac

allowed="$(flags_for "$sub")" || {
  echo "gh: unknown subcommand for this fixture: $sub" >&2
  exit 1
}
allowed=" $(printf '%s' "$allowed" | tr '\n' ' ')"

# The assertion this fixture exists for: every flag-shaped token must be one gh
# defines for this subcommand. `--arg` is not, and must fail here.
for token in "$@"; do
  case "$token" in
    --*=*) flag="${token%%=*}" ;;
    --*) flag="$token" ;;
    -[A-Za-z]) flag="$token" ;;
    *) continue ;;
  esac
  case "$allowed" in
    *" $flag "*) ;;
    *)
      echo "gh: unknown flag: $flag (for \"gh $sub\")" >&2
      exit 1
      ;;
  esac
done

case "$sub" in
  "run list")
    status="$(value_of --status "$@" || value_of -s "$@" || true)"
    if [ "$status" = "success" ]; then
      through_jq "$@" < "$fixture/successful-runs.json"
    else
      printf '[]\n' | through_jq "$@"
    fi
    ;;
  "issue list")
    through_jq "$@" < "$fixture/open-issues.json"
    ;;
  "issue close")
    number=""
    for token in "$@"; do
      case "$token" in
        -*) continue ;;
        *) number="$token"; break ;;
      esac
    done
    [ -n "$number" ] || { echo "gh: issue close needs a number" >&2; exit 1; }
    printf '%s\n' "$number" >> "$fixture/closed.txt"
    ;;
  "issue create")
    title="$(value_of --title "$@" || value_of -T "$@" || true)"
    printf '%s\n' "$title" >> "$fixture/created.txt"
    ;;
  "label create")
    ;;
  api)
    printf '{}\n'
    ;;
esac
''';

  late Directory fixture;

  String path(String relative) => '${fixture.path}/$relative';

  List<String> readLines(String relative) {
    final file = File(path(relative));
    if (!file.existsSync()) return const <String>[];
    return const LineSplitter()
        .convert(file.readAsStringSync())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  /// Writes the fixture repo: a `gh` stand-in on `PATH`, one successful run
  /// created at 2026-12-08T06:25:25Z, and the open issues given.
  String install(List<(int, String)> openIssues) {
    fixture = Directory.systemTemp.createTempSync('zfc_triage_');
    addTearDown(() {
      if (fixture.existsSync()) fixture.deleteSync(recursive: true);
    });

    final bin = Directory(path('bin'))..createSync(recursive: true);
    final gh = File('${bin.path}/gh')..writeAsStringSync(ghStub);
    Process.runSync('chmod', ['+x', gh.path]);

    File(path('successful-runs.json')).writeAsStringSync(
      jsonEncode(<Map<String, String>>[
        <String, String>{
          'createdAt': '2026-12-08T06:25:25Z',
          'url': greenRunUrl,
        },
      ]),
    );
    File(path('open-issues.json')).writeAsStringSync(
      jsonEncode(<Map<String, Object>>[
        for (final (number, body) in openIssues)
          <String, Object>{'number': number, 'body': body},
      ]),
    );
    File(path('closed.txt')).writeAsStringSync('');
    File(path('created.txt')).writeAsStringSync('');
    return bin.path;
  }

  ProcessResult runTriage(String binPath) => Process.runSync(
    'bash',
    [script, '--repo', 'arrrrny/zuraffa_core'],
    environment: <String, String>{
      'PATH': '$binPath:${Platform.environment['PATH']}',
      'TRIAGE_FIXTURE': fixture.path,
    },
  );

  group('recovery close pass', () {
    test('a recovered failure closes its own issue', () {
      final bin = install(<(int, String)>[
        // Filed 24 minutes before the branch went green again: recovered.
        (134, marker(at: '2026-12-08T06:01:03Z')),
        // Filed a day after it: still unrecovered, so it must stay open.
        (137, marker(at: '2026-12-09T06:01:03Z')),
      ]);

      final result = runTriage(bin);

      expect(
        result.exitCode,
        0,
        reason: 'triage exited non-zero:\n${result.stdout}${result.stderr}',
      );
      expect(
        readLines('closed.txt'),
        <String>['134'],
        reason:
            'the recovered issue must close and the unrecovered one must stay '
            'open:\n${result.stdout}${result.stderr}',
      );
      expect(
        readLines('created.txt'),
        isEmpty,
        reason: 'the fixture reports no failed run, so nothing may be filed',
      );
    });

    test('the branch that never recovered closes nothing', () {
      final bin = install(<(int, String)>[
        (137, marker(at: '2026-12-09T06:01:03Z')),
      ]);

      final result = runTriage(bin);

      expect(result.exitCode, 0);
      expect(
        readLines('closed.txt'),
        isEmpty,
        reason:
            'no successful run was created after the marker:\n'
            '${result.stdout}${result.stderr}',
      );
    });

    test('the fixture rejects the flag real gh rejects', () {
      // The historical query, verbatim. If the fixture ever accepts it the case
      // above stops being a regression gate, so the rejection is pinned here
      // instead of assumed.
      final bin = install(const <(int, String)>[]);

      final rejection = Process.runSync(
        '$bin/gh',
        <String>[
          'run',
          'list',
          '--repo',
          'arrrrny/zuraffa_core',
          '--jq',
          '--arg',
          'at',
          '2026-12-08T06:01:03Z',
          r'.[] | select(.createdAt > $at) | .url',
        ],
        environment: <String, String>{'TRIAGE_FIXTURE': fixture.path},
      );

      expect(rejection.exitCode, isNot(0));
      expect(rejection.stderr.toString(), contains('unknown flag: --arg'));
    });
  });
}
