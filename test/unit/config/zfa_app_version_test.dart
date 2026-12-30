import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('compareAppVersions', () {
    test('equal versions compare equal', () {
      expect(compareAppVersions('1.2.3', '1.2.3'), 0);
    });

    test('missing segments are zero', () {
      expect(compareAppVersions('1', '1.0.0'), 0);
      expect(compareAppVersions('1.2', '1.2.0'), 0);
    });

    test('compares each core segment numerically, not lexically', () {
      expect(compareAppVersions('1.9.0', '1.10.0'), lessThan(0));
      expect(compareAppVersions('1.10.0', '1.9.0'), greaterThan(0));
      expect(compareAppVersions('2.0.0', '1.99.99'), greaterThan(0));
      expect(compareAppVersions('1.2.4', '1.2.3'), greaterThan(0));
      expect(compareAppVersions('1.2.3', '1.2.4'), lessThan(0));
    });

    test('a shorter core is smaller when the shared prefix is equal', () {
      expect(compareAppVersions('1.2', '1.2.1'), lessThan(0));
      expect(compareAppVersions('1.2.1', '1.2'), greaterThan(0));
    });

    test('a prerelease sorts before its release', () {
      expect(compareAppVersions('1.0.0-beta', '1.0.0'), lessThan(0));
      expect(compareAppVersions('1.0.0', '1.0.0-beta'), greaterThan(0));
    });

    test('numeric prerelease identifiers compare numerically', () {
      expect(compareAppVersions('1.0.0-beta.2', '1.0.0-beta.10'), lessThan(0));
      expect(
        compareAppVersions('1.0.0-beta.10', '1.0.0-beta.2'),
        greaterThan(0),
      );
    });

    test('a numeric identifier is lower than an alphanumeric one', () {
      expect(compareAppVersions('1.0.0-2', '1.0.0-alpha'), lessThan(0));
      expect(compareAppVersions('1.0.0-alpha', '1.0.0-2'), greaterThan(0));
    });

    test('alphanumeric identifiers compare lexically', () {
      expect(compareAppVersions('1.0.0-alpha', '1.0.0-beta'), lessThan(0));
      expect(compareAppVersions('1.0.0-beta', '1.0.0-alpha'), greaterThan(0));
    });

    test('a longer prerelease wins when its prefix is equal', () {
      expect(compareAppVersions('1.0.0-alpha', '1.0.0-alpha.1'), lessThan(0));
      expect(
        compareAppVersions('1.0.0-alpha.1', '1.0.0-alpha'),
        greaterThan(0),
      );
    });

    test('build metadata is ignored', () {
      expect(compareAppVersions('1.0.0+7', '1.0.0'), 0);
      expect(compareAppVersions('1.0.0-beta+7', '1.0.0-beta'), 0);
    });

    test('surrounding whitespace is trimmed', () {
      expect(compareAppVersions(' 1.0.0 ', '1.0.0'), 0);
    });

    test('an empty version is the lowest version', () {
      expect(compareAppVersions('', '0.0.1'), lessThan(0));
      expect(compareAppVersions('', '0.0.0'), 0);
      expect(compareAppVersions('0.0.1', ''), greaterThan(0));
    });

    test('a non-numeric core segment reads as zero', () {
      expect(compareAppVersions('1.x.0', '1.0.0'), 0);
    });

    test('a leading v/V prefix is stripped before comparing', () {
      expect(compareAppVersions('v2.0.0', '1.9.9'), greaterThan(0));
      expect(compareAppVersions('V1.2.3', '1.2.3'), 0);
      expect(compareAppVersions('v1.2.3', 'V1.2.3'), 0);
    });

    test('a leading v not followed by a digit is not stripped', () {
      // 'version' stays malformed and reads as 0.0.0 (backward compatible),
      // rather than being coerced by a naive strip.
      expect(compareAppVersions('version', '0.0.0'), 0);
      expect(compareAppVersions('version', '1.0.0'), lessThan(0));
    });

    test('a trailing dash with no identifiers reads as a release', () {
      expect(compareAppVersions('1.0.0-', '1.0.0'), 0);
    });

    test('a leading dash reads as a prerelease of the zero core', () {
      expect(compareAppVersions('-beta', '0.0.0-beta'), 0);
    });
  });

  group('tryCompareAppVersions', () {
    test('returns null on a malformed non-numeric core segment', () {
      expect(tryCompareAppVersions('1.2a.0', '1.0.0'), isNull);
      expect(tryCompareAppVersions('1.0.0', '1.2a.0'), isNull);
    });

    test('returns null on an empty version', () {
      expect(tryCompareAppVersions('', '1.0.0'), isNull);
      expect(tryCompareAppVersions('1.0.0', ''), isNull);
    });

    test('returns null when the v prefix is not followed by a digit', () {
      expect(tryCompareAppVersions('version', '1.0.0'), isNull);
    });

    test('returns null on a leading dash (empty core segment)', () {
      expect(tryCompareAppVersions('-1.2.3', '0.0.0'), isNull);
    });

    test('strips a leading v/V prefix and compares', () {
      expect(tryCompareAppVersions('v1.2.3', '1.2.2'), 1);
      expect(tryCompareAppVersions('V1.2.3', '1.2.3'), 0);
    });

    test('still applies SemVer precedence on valid versions', () {
      expect(tryCompareAppVersions('1.10.0', '1.9.0'), 1);
      expect(tryCompareAppVersions('1.0.0-beta', '1.0.0'), -1);
      expect(tryCompareAppVersions('1.0.0+7', '1.0.0'), 0);
    });
  });
}
