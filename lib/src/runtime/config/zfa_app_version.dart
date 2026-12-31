/// Semantic version precedence for the runtime kernel (zuraffa_core#350).
///
/// The version gate compares the device's version with the remote policy's
/// floor and latest versions, so the comparison must be SemVer precedence
/// rather than string order: `1.10.0` is newer than `1.9.0`, and a prerelease
/// sorts before its release.
library;

import 'dart:math' as math;

/// Compares [a] and [b] by SemVer precedence.
///
/// Returns a negative number when [a] is older, zero when the two have equal
/// precedence, and a positive number when [a] is newer.
///
/// - The numeric core compares segment by segment, numerically, with a
///   missing segment read as `0` (`1.2` equals `1.2.0`) and a non-numeric
///   segment read as `0`.
/// - A prerelease (`-beta.2`) sorts before its release (`1.0.0-beta` <
///   `1.0.0`). Prerelease identifiers compare by the SemVer rules: numeric
///   identifiers numerically and below alphanumeric ones, alphanumeric ones
///   lexically, and a shorter list below a longer one sharing its prefix.
/// - Build metadata (`+7`) is ignored.
/// - Surrounding whitespace is trimmed, and an empty string is the lowest
///   version (`0.0.0`), so an unknown version never looks newer than a known
///   one.
/// - A single leading `v`/`V` prefix followed by a digit is stripped, so a
///   tag like `v2.0.0` compares as `2.0.0`. A leading `v`/`V` not followed
///   by a digit is not stripped and reads as a non-numeric segment (`0`).
int compareAppVersions(String a, String b) {
  return _compareParsed(_ParsedVersion.parse(a), _ParsedVersion.parse(b));
}

/// Strict variant of [compareAppVersions]: returns `null` when either
/// version is empty or has a non-numeric or negative core segment, so a
/// caller can refuse to compare malformed input instead of silently
/// coercing it to `0.0.0` (which could false-trigger an upgrade lock).
///
/// A single leading `v`/`V` prefix followed by a digit is accepted on both
/// sides; otherwise the SemVer precedence rules of [compareAppVersions]
/// apply.
int? tryCompareAppVersions(String a, String b) {
  final left = _ParsedVersion.tryParse(a);
  final right = _ParsedVersion.tryParse(b);
  if (left == null || right == null) return null;
  return _compareParsed(left, right);
}

/// The SemVer precedence comparison of two already-parsed versions.
int _compareParsed(_ParsedVersion left, _ParsedVersion right) {
  final coreLength = math.max(left.core.length, right.core.length);
  for (var i = 0; i < coreLength; i++) {
    final leftSegment = i < left.core.length ? left.core[i] : 0;
    final rightSegment = i < right.core.length ? right.core[i] : 0;
    if (leftSegment != rightSegment) {
      return leftSegment < rightSegment ? -1 : 1;
    }
  }

  // A release outranks any prerelease of the same core.
  if (left.prerelease.isEmpty && right.prerelease.isEmpty) return 0;
  if (left.prerelease.isEmpty) return 1;
  if (right.prerelease.isEmpty) return -1;

  final prereleaseLength = math.max(
    left.prerelease.length,
    right.prerelease.length,
  );
  for (var i = 0; i < prereleaseLength; i++) {
    // A shorter identifier list loses against a longer one with the same
    // prefix (SemVer rule: `alpha` < `alpha.1`).
    if (i >= left.prerelease.length) return -1;
    if (i >= right.prerelease.length) return 1;
    final leftIdentifier = left.prerelease[i];
    final rightIdentifier = right.prerelease[i];
    final leftNumber = int.tryParse(leftIdentifier);
    final rightNumber = int.tryParse(rightIdentifier);
    if (leftNumber != null && rightNumber != null) {
      if (leftNumber != rightNumber) return leftNumber < rightNumber ? -1 : 1;
    } else if (leftNumber != null) {
      // Numeric identifiers are always lower than alphanumeric ones.
      return -1;
    } else if (rightNumber != null) {
      return 1;
    } else {
      final lexical = leftIdentifier.compareTo(rightIdentifier);
      if (lexical != 0) return lexical < 0 ? -1 : 1;
    }
  }
  return 0;
}

/// Strips a single leading `v`/`V` prefix when it is followed by a digit,
/// so a tag like `v2.0.0` compares as `2.0.0`. A leading `v`/`V` not
/// followed by a digit (`version`) is left intact and reads as a
/// non-numeric segment.
String _stripVPrefix(String text) {
  if (text.length >= 2 &&
      (text[0] == 'v' || text[0] == 'V') &&
      text.codeUnitAt(1) >= 0x30 &&
      text.codeUnitAt(1) <= 0x39) {
    return text.substring(1);
  }
  return text;
}

/// A version split into the parts SemVer precedence reads.
final class _ParsedVersion {
  const _ParsedVersion(this.core, this.prerelease);

  /// The numeric core segments, left to right.
  final List<int> core;

  /// The dot-separated prerelease identifiers; empty for a release.
  final List<String> prerelease;

  /// Parses [version], dropping build metadata and tolerating junk segments.
  factory _ParsedVersion.parse(String version) {
    var text = _stripVPrefix(version.trim());
    if (text.isEmpty) return const _ParsedVersion(<int>[0], <String>[]);

    final buildIndex = text.indexOf('+');
    if (buildIndex >= 0) text = text.substring(0, buildIndex);

    var coreText = text;
    var prereleaseText = '';
    final prereleaseIndex = text.indexOf('-');
    if (prereleaseIndex >= 0) {
      coreText = text.substring(0, prereleaseIndex);
      prereleaseText = text.substring(prereleaseIndex + 1);
    }

    final core = <int>[
      for (final segment in coreText.split('.')) int.tryParse(segment) ?? 0,
    ];
    final prerelease = prereleaseText.isEmpty
        ? const <String>[]
        : prereleaseText.split('.');
    return _ParsedVersion(core, prerelease);
  }

  /// Parses [version] strictly: `null` when it is empty or any core segment
  /// is not a non-negative integer. A single leading `v`/`V` prefix followed
  /// by a digit is accepted; build metadata and prerelease handling match
  /// [parse].
  static _ParsedVersion? tryParse(String version) {
    final text = _stripVPrefix(version.trim());
    if (text.isEmpty) return null;

    final buildIndex = text.indexOf('+');
    final withoutBuild = buildIndex >= 0 ? text.substring(0, buildIndex) : text;

    final prereleaseIndex = withoutBuild.indexOf('-');
    final coreText = prereleaseIndex >= 0
        ? withoutBuild.substring(0, prereleaseIndex)
        : withoutBuild;

    final core = <int>[];
    for (final segment in coreText.split('.')) {
      final value = int.tryParse(segment);
      if (value == null || value < 0) return null;
      core.add(value);
    }

    final prereleaseText = prereleaseIndex >= 0
        ? withoutBuild.substring(prereleaseIndex + 1)
        : '';
    final prerelease = prereleaseText.isEmpty
        ? const <String>[]
        : prereleaseText.split('.');
    return _ParsedVersion(core, prerelease);
  }
}
