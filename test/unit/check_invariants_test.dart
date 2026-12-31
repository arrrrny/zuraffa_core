import 'dart:io';

import 'package:test/test.dart';

import '../../tool/check_invariants.dart';

/// The ZFA010 wire-codec scan (issue #77): a concrete class that declares a
/// `toWire()` method or a static `fromWire(...)` in a library WITHOUT a
/// `part '<name>.zorphy.dart';` directive is the hand-rolled-codec drift the
/// gate fails on. Abstract `$<Name>` specs, generated part files and the
/// explicit allowlist are exempt.
void main() {
  group('ZFA010 wire-codec scan (check_invariants)', () {
    test('a concrete class with a toWire() method and no part is flagged', () {
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
class Example {
  Map<String, Object?> toWire() => <String, Object?>{'a': 1};
}
''',
        allowlist: const <String>{},
      );
      expect(violations, isNotEmpty);
      expect(violations.single, contains('Example'));
    });

    test(
      'a concrete class with a static fromWire(...) and no part is flagged',
      () {
        final violations = checkWireCodecs(
          path: 'lib/src/example.dart',
          content: '''
class Example {
  static Example? fromWire(Object? raw) => null;
}
''',
          allowlist: const <String>{},
        );
        expect(violations, isNotEmpty);
        expect(violations.single, contains('Example'));
      },
    );

    test('an abstract \$<Name> spec is exempt', () {
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
abstract class \$Example {
  Map<String, Object?> toWire();
  static Example fromWire(Object? raw) => Example();
}
''',
        allowlist: const <String>{},
      );
      expect(violations, isEmpty);
    });

    test('a part directive does NOT exempt a second concrete codec', () {
      // The generated sibling covers the `$<Name>` spec only: a concrete class
      // that hand-rolls its own codec in the same library is still drift.
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
part 'example.zorphy.dart';

class Example {
  Map<String, Object?> toWire() => <String, Object?>{};
}
''',
        allowlist: const <String>{},
        classAllowlist: const {},
      );
      expect(violations, isNotEmpty);
      expect(violations.single, contains('Example'));
    });

    test(
      'an allowlisted (path, className) pair is exempt, its sibling is not',
      () {
        const entries =
            <({String path, String className}), ({int issue, String date})>{
              (path: 'lib/src/example.dart', className: 'Legacy'): (
                issue: 77,
                date: '2026-12-06',
              ),
            };
        final violations = checkWireCodecs(
          path: 'lib/src/example.dart',
          content: '''
class Legacy {
  Map<String, Object?> toWire() => <String, Object?>{};
}

class Fresh {
  Map<String, Object?> toWire() => <String, Object?>{};
}
''',
          allowlist: const <String>{},
          classAllowlist: entries,
        );
        expect(violations.single, contains('Fresh'));
        expect(violations.single, isNot(contains('Legacy')));
      },
    );

    test('a factory fromWire(...) is a concrete wire entrypoint', () {
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
class Example {
  factory Example.fromWire(Object? raw) => Example();
}
''',
        allowlist: const <String>{},
        classAllowlist: const {},
      );
      expect(violations.single, contains('Example'));
    });

    test('a call to .toWire() is not a declaration', () {
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
class Example {
  void send(Object patch) {
    final wire = patch.toWire();
  }
}
''',
        allowlist: const <String>{},
      );
      expect(violations, isEmpty);
    });

    test('a bare toWire(...) invocation is not a declaration', () {
      // A closure parameter is called exactly like a method, so the scan must
      // not read `wireOutput: toWire(value)` as a hand-rolled codec: the
      // named-argument `:` in front of it is what disqualifies the match.
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
class Example {
  void send(Object value, Object Function(Object) toWire) {
    store(wireOutput: toWire(value));
  }
}
''',
        allowlist: const <String>{},
      );
      expect(violations, isEmpty);
    });

    test('an allowlisted path is exempt', () {
      final violations = checkWireCodecs(
        path: 'lib/src/grandfathered.dart',
        content: '''
class Grandfathered {
  Map<String, Object?> toWire() => <String, Object?>{};
}
''',
        allowlist: const <String>{'lib/src/grandfathered.dart'},
      );
      expect(violations, isEmpty);
    });

    test('the default allowlist is empty: no #77 offender remains', () {
      // zuraffa_core#325: every original offender is resolved, so a new
      // exemption is a regression, not a grandfather clause.
      expect(zfa010Allowlist, isEmpty);
      expect(zfa010AllowlistEntries, isEmpty);
    });

    test('checkDirectory flags a hand-rolled codec fixture under lib/', () {
      final dir = Directory.systemTemp.createTempSync('zfa010');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Directory('${dir.path}/lib')..createSync(recursive: true);
      File('${lib.path}/bad.dart').writeAsStringSync(
        'class Bad {\n  Map<String, Object?> toWire() => <String, Object?>{};\n}\n',
      );
      final violations = checkDirectory(lib, allowlist: const <String>{});
      expect(violations, isNotEmpty);
      expect(violations.join('\n'), contains('Bad'));
    });
  });

  /// ZFC-B2: AGENTS.md rule 4 is "zero `catch (e)` without an `on` clause", and
  /// a rule a gate cannot see is a rule that rots. The scan fails on a `catch`
  /// whose clause names no type.
  group('typed-catch scan (check_invariants)', () {
    List<String> scan(String content, {String path = 'lib/src/example.dart'}) =>
        checkTypedCatches(path: path, content: content);

    test('a bare catch (error) is flagged', () {
      final violations = scan('''
Future<void> run() async {
  try {
    await work();
  } catch (error) {
    log(error);
  }
}
''');
      expect(violations, hasLength(1));
      expect(violations.single, contains('lib/src/example.dart:4'));
      expect(violations.single, contains('untyped catch'));
    });

    test('a bare catch with a stack trace is flagged', () {
      final violations = scan('''
Future<void> run() async {
  try {
    await work();
  } catch (error, stackTrace) {
    log(error, stackTrace: stackTrace);
  }
}
''');
      expect(violations, hasLength(1));
    });

    test('on AppFailure / on Object / on ZfaContextAbortedException pass', () {
      final violations = scan('''
Future<void> run() async {
  try {
    await work();
  } on AppFailure catch (failure) {
    log(failure);
  } on Object catch (error, stackTrace) {
    log(error, stackTrace: stackTrace);
  } on ZfaContextAbortedException catch (aborted) {
    log(aborted);
  }
}
''');
      expect(violations, isEmpty);
    });

    test('an on clause wrapped over several lines still counts as typed', () {
      // The window is the whole statement, not a fixed number of lines: a
      // generic type broken across lines is legal typed code, and a false
      // positive here would block a merge.
      final violations = scan('''
void run() {
  try {
    work();
  } on SomeGeneric<
      A,
      B,
      C> catch (error) {
    log(error);
  }
}
''');
      expect(violations, isEmpty);
    });

    test('a function type is a type clause too', () {
      // `on void Function()` is a legal `on` clause; its parentheses must not
      // make the gate read it as untyped.
      final violations = scan('''
void run() {
  try {
    work();
  } on void Function() catch (callback) {
    log(callback);
  }
}
''');
      expect(violations, isEmpty);
    });

    test('a bare catch after a multi-line try body is still flagged', () {
      final violations = scan('''
void run() {
  try {
    first();
    second();
  } catch (error) {
    log(error);
  }
}
''');
      expect(violations, hasLength(1));
    });

    test('every untyped catch in one file is reported, not just the first', () {
      final violations = scan('''
void a() {
  try {
    work();
  } catch (error) {
    log(error);
  }
}

void b() {
  try {
    work();
  } catch (error) {
    log(error);
  }
}
''');
      expect(violations, hasLength(2));
    });

    test('a catch inside a string or a comment is not a violation', () {
      final violations = scan('''
/// `catch (error)` in prose is not a catch clause.
void a() {
  // try {} catch (error) {}
  final sample = 'try {} catch (error) {}';
  log(sample);
}
''');
      expect(violations, isEmpty);
    });

    test(
      'a generated part is exempt — its bodies are emitted, never written',
      () {
        final violations = scan(
          'void a() {\n  try {\n    work();\n  } catch (error) {\n'
          '    log(error);\n  }\n}\n',
          path: 'lib/src/durable/task/zfa_task_checkpoint.zorphy.dart',
        );
        expect(violations, isEmpty);
      },
    );

    test('checkDirectory reports an untyped catch in a fixture under lib/', () {
      final dir = Directory.systemTemp.createTempSync('zfc-b2');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Directory('${dir.path}/lib')..createSync(recursive: true);
      File('${lib.path}/bad.dart').writeAsStringSync(
        'void a() {\n  try {\n    work();\n  } catch (error) {\n'
        '    log(error);\n  }\n}\n',
      );
      final violations = checkDirectory(lib, allowlist: const <String>{});
      expect(violations.join('\n'), contains('untyped catch'));
      expect(violations.join('\n'), contains('untyped catch'));
    });
  });

  // issue #705: the comment/string stripper (tool/check_invariants.dart
  // _codeOnlyLines) lost track of string boundaries on raw strings, nested
  // block comments and non-raw triple-quoted strings, silently blinding (or
  // false-positiving) every later invariant check. Each test feeds a file
  // whose correct verdict the buggy lexer gets wrong.
  group('lexer stripper: raw strings, nested comments, triple quotes (issue #705)', () {
    List<String> scan(String content, {String path = 'lib/src/example.dart'}) =>
        checkTypedCatches(path: path, content: content);

    test('a raw string r"\'" does not swallow a later bare catch', () {
      // `r'\'` is a raw string: the backslash is literal and does not escape
      // the closing quote. The buggy lexer treated `\` as an escape, never
      // closed the string, and blanked the whole rest of the file — including
      // the real bare catch below — as string content.
      final violations = scan(r'''
final s = r'\';
void a() {
  try {
    work();
  } catch (e) {
    log(e);
  }
}
''');
      expect(violations, hasLength(1));
      expect(violations.single, contains('untyped catch'));
    });

    test('a nested block comment does not swallow a later bare catch', () {
      // `/* /* */ ' */` nests: the comment is still open after the first `*/`.
      // The buggy lexer closed on the first `*/`, then the stray `'` opened a
      // phantom string that blanked the real bare catch below.
      final violations = scan(r'''
/* /* */ ' */
void a() {
  try {
    work();
  } catch (e) {
    log(e);
  }
}
''');
      expect(violations, hasLength(1));
      expect(violations.single, contains('untyped catch'));
    });

    test(
      'a non-raw triple-quoted string with an escaped quote sequence does not '
      'false-positive a catch inside it',
      () {
        // `\"""` inside a non-raw triple string is an escaped quote plus a
        // quote — the string stays open. The buggy lexer ignored the backslash
        // and closed early, flagging the fake catch below as code.
        final violations = scan(r'''
final s = """
real text \""" still string
catch (e) {
  fake();
}
""";
''');
        expect(violations, isEmpty);
      },
    );

    test(
      'a non-raw string escape still closes correctly and does not swallow a '
      'later catch',
      () {
        // Guard: the fix must not break backslash escaping in ordinary
        // single-quoted strings — `\'` escapes, the string closes at the next
        // unescaped quote, and the real bare catch is still flagged.
        final violations = scan(r'''
final q = 'it\'s fine';
void a() {
  try {
    work();
  } catch (e) {
    log(e);
  }
}
''');
        expect(violations, hasLength(1));
        expect(violations.single, contains('untyped catch'));
      },
    );
  });

  // zuraffa_core#152: the persisted task id and the WAL intent digest are built
  // from ONE canonical-JSON encoder, so the gate fails closed on a second copy.
  group('canonical-JSON encoder is single-sourced (check_invariants)', () {
    test('a second private canonical-JSON encoder is flagged (issue #152)', () {
      final violations = checkCanonicalJsonEncoders(
        path: 'lib/src/durable/task/zfa_task_runner.dart',
        content: '''
class ZfaTask {
  String get taskId => '\$name@v\$version#\${_canonicalJson(input)}';

  static String _canonicalJson(Object? value) {
    if (value is List) return '[\${value.map(_canonicalJson).join(',')}]';
    return jsonEncode(value);
  }
}
''',
      );
      expect(violations, hasLength(1));
      expect(violations.single, contains('second canonical-JSON encoder'));
      expect(violations.single, contains('_canonicalJson'));
      expect(violations.single, contains(canonicalJsonEncoderPath));
    });

    test('the encoder\'s own library may keep private helpers', () {
      final violations = checkCanonicalJsonEncoders(
        path: canonicalJsonEncoderPath,
        content: '''
String zfaCanonicalJson(Object? value) => _canonicalNumber(value);

String _canonicalNumber(Object? value) => jsonEncode(value);
''',
      );
      expect(violations, isEmpty);
    });

    test('a CALL to a canonical encoder is not a declaration', () {
      final violations = checkCanonicalJsonEncoders(
        path: 'lib/src/durable/wal/zfa_wal_journal.dart',
        content: '''
String digest(Object? wire) {
  final canonical = _canonicalJson(wire);
  return _canonicalJson(wire);
}

Future<String> digestAsync(Object? wire) async {
  await _canonicalJson(wire);
  return _canonicalJson(wire);
}
''',
      );
      expect(violations, isEmpty);
    });

    test('canonicalJsonDeclarations finds both public halves', () {
      expect(
        canonicalJsonDeclarations('''
String zfaCanonicalJson(Object? value) => '{}';

String zfaCanonicalDigest(Object? value) => 'x';

String _privateHelper(Object? value) => 'y';
'''),
        <String, int>{'zfaCanonicalJson': 1, 'zfaCanonicalDigest': 1},
      );
    });

    test('checkDirectory pins the encoder to exactly one library', () {
      final dir = Directory.systemTemp.createTempSync('zfa152');
      addTearDown(() => dir.deleteSync(recursive: true));
      final owner = File('${dir.path}/$canonicalJsonEncoderPath');
      owner.parent.createSync(recursive: true);
      owner.writeAsStringSync('''
String zfaCanonicalJson(Object? value) => '{}';

String zfaCanonicalDigest(Object? value) => 'x';
''');
      final stray = File('${dir.path}/lib/src/durable/stray.dart');
      stray.writeAsStringSync('String zfaCanonicalDigest(Object? v) => "y";\n');

      final violations = checkDirectory(
        Directory('${dir.path}/lib'),
        allowlist: const <String>{},
      );
      final canonical = violations
          .where((v) => v.contains('zfaCanonicalDigest'))
          .toList();
      expect(canonical, hasLength(1));
      expect(canonical.single, contains('must be declared exactly once'));
      expect(canonical.single, contains('lib/src/durable/stray.dart'));
    });

    test('a second declaration inside the owner file is a violation', () {
      // `owners.length == 1` only says "declared in one file": the owner can
      // still declare a symbol twice (a top-level function and a class member),
      // which is the same forked-encoder drift the gate fails closed on.
      final dir = Directory.systemTemp.createTempSync('zfa152dup');
      addTearDown(() => dir.deleteSync(recursive: true));
      final owner = File('${dir.path}/$canonicalJsonEncoderPath');
      owner.parent.createSync(recursive: true);
      owner.writeAsStringSync('''
String zfaCanonicalJson(Object? value) => '{}';

String zfaCanonicalDigest(Object? value) => 'x';

class Encoder {
  String zfaCanonicalJson(Object? value) => '{}';
}
''');

      final violations = checkDirectory(
        Directory('${dir.path}/lib'),
        allowlist: const <String>{},
      );
      final canonical = violations
          .where((v) => v.contains('zfaCanonicalJson'))
          .toList();
      expect(canonical, hasLength(1));
      expect(canonical.single, contains('must be declared exactly once'));
      expect(canonical.single, contains('(2x)'));
    });
  });
}
