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

    test('the default allowlist carries the four #77 offenders', () {
      expect(
        zfa010Allowlist,
        contains('lib/src/runtime/plugin/zfa_plugin_contract.dart'),
      );
      expect(
        zfa010Allowlist,
        contains('lib/src/runtime/state/zfa_feature_state.dart'),
      );
      expect(zfa010Allowlist, contains('lib/src/runtime/link/zfa_link.dart'));
      expect(
        zfa010Allowlist,
        contains('lib/src/durable/sync/zfa_sync_outbox.dart'),
      );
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

  /// Rule 4 (issue #151): every catch names what it catches.
  group('rule 4 untyped-catch scan (check_invariants)', () {
    List<String> scan(String content) =>
        checkUntypedCatches(path: 'lib/src/example.dart', content: content);

    test('a bare catch clause is flagged with its line', () {
      final violations = scan('''
void f() {
  try {
    g();
  } catch (error) {
    rethrow;
  }
}
''');
      expect(violations, hasLength(1));
      // Dart strips the first newline of a `'''` literal, so `void f()` is
      // line 1 and the catch clause is line 4.
      expect(violations.single, contains('example.dart:4'));
      expect(violations.single, contains('untyped catch'));
    });

    test('a catch with a stack trace is still untyped', () {
      expect(
        scan('''
void f() {
  try {
    g();
  } catch (error, stack) {
    rethrow;
  }
}
'''),
        hasLength(1),
      );
    });

    test('on Object catches are accepted', () {
      expect(
        scan('''
void f() {
  try {
    g();
  } on Object catch (error) {
    rethrow;
  }
}
'''),
        isEmpty,
      );
    });

    test('a typed catch with a multi-word guard is accepted', () {
      expect(
        scan('''
void f() {
  try {
    g();
  } on Map<String, Object?> catch (error) {
    rethrow;
  }
}
'''),
        isEmpty,
      );
    });

    test('an on-guard wrapped onto the previous line is accepted', () {
      expect(
        scan('''
void f() {
  try {
    g();
  } on FormatException
  catch (error) {
    rethrow;
  }
}
'''),
        isEmpty,
      );
    });

    test('a catch written in a comment or a string is not a handler', () {
      expect(
        scan('''
// The breadth is deliberate, not a stray } catch (e) {
/// Catch `catch (error)` carefully.
const String note = '} catch (error) {';
void f() {}
'''),
        isEmpty,
      );
    });

    test('checkFile reports the untyped catch beside the other invariants', () {
      final violations = checkFile(
        path: 'lib/src/example.dart',
        content: 'class ThingImpl {}\nvoid f() {\n  try {\n    g();\n  } catch (e) {}\n}\n',
        allowlist: const <String>{},
      );
      expect(violations.join('\n'), contains('identifier ending in Impl'));
      expect(violations.join('\n'), contains('untyped catch'));
    });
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
