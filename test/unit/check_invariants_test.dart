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

    test('a library with a part .zorphy.dart directive is exempt', () {
      final violations = checkWireCodecs(
        path: 'lib/src/example.dart',
        content: '''
part 'example.zorphy.dart';

class Example {
  Map<String, Object?> toWire() => <String, Object?>{};
}
''',
        allowlist: const <String>{},
      );
      expect(violations, isEmpty);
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
}
