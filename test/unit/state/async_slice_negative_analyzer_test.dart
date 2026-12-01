import 'dart:io';

import 'package:test/test.dart';

/// ZFC-010 acceptance: a compile-time negative analyzer test.
///
/// dev.10 emits `AsyncSliceFailedCopyWith<T>` whose `staleData` setter is typed
/// `T?`. Passing a value of the wrong type (`'wrong'` into an
/// `AsyncSliceFailed<int>`) must therefore be a *compile-time* type error, not a
/// runtime surprise. The only honest way to assert "this does not compile" is to
/// run the analyzer over a snippet that contains the bad call and require it to
/// report a type error.
///
/// The snippet lives in a temp file OUTSIDE the committed tree (so the repo's
/// own `dart analyze` stays clean) and is analyzed against the package's own
/// package config, so `package:zuraffa_core/...` resolves to this working copy.
void main() {
  test('copyWith(staleData: <wrong type>) is a compile-time type error', () {
    final packageConfig = File(
      '.dart_tool/package_config.json',
    ).absolute.resolveSymbolicLinksSync();

    final dir = Directory.systemTemp.createTempSync(
      'issue-11-negative-19a16d41-',
    );
    final snippet = File('${dir.path}/bad_copy_with.dart');
    snippet.writeAsStringSync('''
import 'package:zuraffa_core/zuraffa_core.dart';

// The staleData setter is typed int?; a String is a compile-time type error.
void main() {
  final slice = AsyncSlice<int>.failed(
    failure: AppFailure.network(message: 'x'),
    staleData: 1,
  ) as AsyncSliceFailed<int>;
  slice.copyWith(staleData: 'wrong');
}
''');

    try {
      final result = Process.runSync('dart', <String>[
        'analyze',
        '--packages',
        packageConfig,
        snippet.path,
      ]);

      final output = '${result.stdout}\n${result.stderr}';
      // The analyzer must fail (non-zero) AND report the type mismatch on the
      // copyWith(staleData: 'wrong') call — a clean run would mean the field is
      // not typed T?, i.e. the sentinel typing dev.10 is supposed to emit is
      // missing.
      expect(
        result.exitCode,
        isNot(0),
        reason: 'expected a type error, analyzer said:\n$output',
      );
      expect(
        output,
        contains('argument_type_not_assignable'),
        reason: 'expected argument_type_not_assignable, got:\n$output',
      );
      // The violation is on the copyWith line (line 10) and names the int?
      // parameter type the String was assigned to.
      expect(
        output,
        contains('bad_copy_with.dart:9'),
        reason: 'expected the violation on the copyWith line, got:\n$output',
      );
      expect(
        output,
        contains('int?'),
        reason: 'expected the violation to name the int? type, got:\n$output',
      );
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
