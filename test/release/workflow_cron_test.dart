import 'dart:io';

import 'package:test/test.dart';

/// Every scheduled workflow in this repository must carry a five-field cron.
///
/// GitHub takes `minute hour day month weekday`. A sixth field is rejected, and
/// the rejection is silent in the worst way: the workflow never schedules, and
/// every push creates a run named after the workflow's file path that fails
/// without a job — which reads like an infrastructure blip rather than a typo.
/// `'13 3,15 * * * *'` shipped that way and the queue janitor stopped running
/// entirely: the one job whose purpose is to free starved slots was itself
/// starved.
///
/// The extraction is a pure function ([cronOffendersInContent]) so the gate can
/// prove it rejects a bypass probe (a six-field cron) and is not vacuous, while
/// the real tree is scanned with the same function. Parsing is dependency-free:
/// a YAML package here would be a tool-time dependency this gate does not need
/// (and `pubspec.yaml` is outside this issue's scope, so it cannot be declared).
void main() {
  group('every cron in .github/workflows declares five fields', () {
    test('the real workflows all pass', () {
      final workflowsDir = _workflowsDir();
      final offenders = <String>[];
      for (final entity in workflowsDir.listSync()) {
        if (entity is! File) continue;
        if (!entity.path.endsWith('.yml') && !entity.path.endsWith('.yaml')) {
          continue;
        }
        offenders.addAll(
          cronOffendersInContent(entity.readAsStringSync(), entity.path),
        );
      }
      expect(
        offenders,
        isEmpty,
        reason: 'a cron takes five fields: minute hour day month weekday',
      );
    });

    group('the gate is not vacuous', () {
      test('a six-field cron is flagged (the bypass probe)', () {
        // The historical janitor-starving cron.
        expect(
          cronOffendersInContent(
            "on:\n  schedule:\n    - cron: '13 3,15 * * * *'\n",
            'w.yml',
          ),
          isNotEmpty,
          reason: 'a six-field cron must be rejected',
        );
      });

      test('a five-field cron is not flagged', () {
        expect(
          cronOffendersInContent(
            "on:\n  schedule:\n    - cron: '13 3,15 * * *'\n",
            'w.yml',
          ),
          isEmpty,
        );
      });

      test('an empty cron is flagged', () {
        expect(
          cronOffendersInContent('on:\n  schedule:\n    - cron: ""\n', 'w.yml'),
          isNotEmpty,
          reason: 'an empty cron is not a valid five-field schedule',
        );
      });

      test(
        'a quoted five-field cron with a trailing comment is not flagged',
        () {
          expect(
            cronOffendersInContent(
              "schedule:\n  - cron: '0 3 * * *'  # nightly\n",
              'w.yml',
            ),
            isEmpty,
          );
        },
      );

      test('a non-cron line mentioning cron is NOT flagged', () {
        // A run script that merely contains the word cron must not trip the
        // gate — only real `cron:` keys are schedule fields.
        expect(
          cronOffendersInContent('run: echo "cron: * * * * * *"\n', 'w.yml'),
          isEmpty,
        );
      });
    });
  });
}

/// Offender strings for every `cron:` key in [content] whose value is not
/// exactly five whitespace-separated fields.
///
/// Handles the shapes GitHub workflows actually use: the optional list dash,
/// spaces around the colon, single/double quotes, a trailing `#` comment, and
/// an empty value. A line that only mentions `cron` inside a longer key or a
/// scalar (not a `cron:` key at the start of the line) is not a schedule field.
List<String> cronOffendersInContent(String content, String path) {
  final offenders = <String>[];
  final lines = content.split('\n');
  for (var index = 0; index < lines.length; index++) {
    final match = RegExp(r'''^\s*(?:-\s*)?cron\s*:\s*(.*?)\s*$''')
        .firstMatch(lines[index]);
    if (match == null) continue;
    var expression = match.group(1)!.trim();
    final commentIdx = expression.indexOf('#');
    if (commentIdx >= 0) expression = expression.substring(0, commentIdx);
    expression = expression.trim();
    if (expression.length >= 2 &&
        ((expression.startsWith('"') && expression.endsWith('"')) ||
            (expression.startsWith("'") && expression.endsWith("'")))) {
      expression = expression.substring(1, expression.length - 1);
    }
    if (expression.isEmpty) {
      offenders.add('$path:${index + 1}  ""  (empty cron)');
      continue;
    }
    final fields = expression.split(RegExp(r'\s+'));
    if (fields.length != 5) {
      offenders.add(
        '$path:${index + 1}  "$expression"  (${fields.length} fields)',
      );
    }
  }
  return offenders;
}

/// The `.github/workflows` directory, walking up from the current directory to
/// the repository root (the package root when run via `dart test`).
Directory _workflowsDir() {
  var directory = Directory.current;
  while (!Directory('${directory.path}/.github/workflows').existsSync()) {
    if (directory.parent.path == directory.path) {
      fail('no .github/workflows above ${Directory.current.path}');
    }
    directory = directory.parent;
  }
  return Directory('${directory.path}/.github/workflows');
}
