/// PII-redaction guardrails for flight-recorder capture (issue #351).
///
/// A flight recorder persists production payloads, so it is the one kernel
/// seam where a raw token or an email address could outlive the process in a
/// file someone attaches to a bug report. Two layers keep that from
/// happening, and neither relies on a producer remembering to be careful:
///
/// - **Structural redaction** ([ZfaPiiRedactionPolicy.redact]) replaces every
///   value under a sensitive key with [zfaRedactedMarker], recursively through
///   maps and lists. A key is sensitive when its normalized form contains one
///   of [ZfaPiiRedactionPolicy.sensitiveKeyFragments] (`authorization`,
///   `token`, `cookie`, `email`, …) or when the producing archetype declared
///   it redacted.
/// - **Value scrubbing** rewrites bearer tokens, Basic credentials, JWTs,
///   email addresses and URL query secrets embedded inside otherwise innocent
///   strings, so `message: 'sent Bearer abc'` or `url: '…?api_key=…'` does
///   not leak the credential just because the key is called `message`.
///
/// `@ZorphyRedacted()` is what the generator turns into a `<redacted>` marker
/// in an archetype's `toString()`; the generated wire codec deliberately keeps
/// the field value (equality, `copyWith` and patch semantics depend on it). A
/// kernel cannot read the annotation back at runtime, so the archetype's
/// owner declares the same field set to the recorder
/// ([ZfaPiiRedactionPolicy.withRedactedFields]) and the policy honors it. The
/// name-fragment layer is the fail-safe for the fields nobody declared.
///
/// [ZfaPiiRedactionPolicy.assertRedacted] is the guardrail a host runs on a
/// bundle before it leaves the device: it walks the payload and throws on any
/// sensitive key (or declared redacted field) or sensitive value shape that
/// survived redaction, and fails closed on cyclic or over-`maxDepth` payloads
/// instead of overflowing the stack.
library;

import 'package:meta/meta.dart';

/// The marker written in place of a redacted value.
///
/// It is deliberately not a valid token, email or JWT shape, so a redacted
/// payload can be scanned again without matching its own marker.
const String zfaRedactedMarker = '<redacted>';

/// The default key fragments whose presence marks a field sensitive.
///
/// Matching is on the normalized key (lowercased, every non-alphanumeric
/// character dropped) and by substring, so `x-api-key`, `apiKey` and
/// `X_API_KEY` all contain `apikey`. Over-redacting is the intended failure
/// direction: a trace with one harmless field hidden still replays, while one
/// leaked token cannot be un-leaked.
const Set<String> zfaDefaultSensitiveKeyFragments = <String>{
  'authorization',
  'cookie',
  'credential',
  'password',
  'passwd',
  'secret',
  'token',
  'apikey',
  'privatekey',
  'session',
  'email',
  'phone',
  'iban',
  'cardnumber',
  'ssn',
  'passport',
};

/// A bearer credential inside a free-form string.
///
/// The class is lowercase-only on purpose: the pattern is case-insensitive, so
/// an `A-Z` range beside `a-z` is redundant and makes its own range mutant
/// equivalent (unkillable). One letter range keeps every mutant testable.
final RegExp _bearerPattern = RegExp(
  r'Bearer\s+[a-z0-9._~+/=-]+',
  caseSensitive: false,
);

/// A `Basic` auth credential inside a free-form string.
///
/// The class is lowercase-only on purpose, for the same reason as
/// [_bearerPattern]. It excludes `<`/`>`, so the redaction marker
/// `<redacted>` does not re-match itself (see the negative control).
final RegExp _basicAuthPattern = RegExp(
  r'Basic\s+[a-z0-9+/=_-]+',
  caseSensitive: false,
);

/// A compact JWT (`header.payload.signature`).
final RegExp _jwtPattern = RegExp(
  r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
);

/// An email address.
final RegExp _emailPattern = RegExp(
  r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
);

/// The non-alphanumeric separator set used when normalizing a key.
///
/// Hoisted out of `_normalizeKey` so a key lookup compiles it once instead of
/// once per fragment: `isSensitiveKey` normalizes the key plus every default
/// fragment (17 constructions per call).
final RegExp _nonAlnumPattern = RegExp(r'[^a-z0-9]');

/// A URL query secret (`?api_key=…`, `&access_token=…`, …).
///
/// The value stops at the next parameter (`&`), the fragment (`#`) or whitespace
/// so sibling parameters such as `&ok=1` are preserved, and it excludes `<`/`>`
/// so the redaction marker `<redacted>` is not re-matched as a live secret; the
/// negative control pins that an already-redacted `?token=<redacted>` passes
/// [ZfaPiiRedactionPolicy.assertRedacted].
final RegExp _urlQuerySecretPattern = RegExp(
  r'([?&](?:api_?key|access_?token|token|secret|password|passwd)=)[^&#\s<>]+',
  caseSensitive: false,
);

/// Normalizes a key for fragment matching: lowercase, alphanumerics only.
String _normalizeKey(String key) =>
    key.toLowerCase().replaceAll(_nonAlnumPattern, '');

/// Escapes one map key as an RFC 6901 reference token: `~` → `~0` first,
/// then `/` → `~1`. The `~` replacement must come first — reversing the order
/// would rewrite the `~` inside the inserted `~1` into `~01`. Every map key on
/// an [ZfaPiiRedactionPolicy.assertRedacted] path is escaped this way, so the
/// pointer names the same field `redact` addressed.
String _escapePointerToken(String token) =>
    token.replaceAll('~', '~0').replaceAll('/', '~1');

/// Rewrites every credential-shaped substring of [value] with
/// [zfaRedactedMarker].
String _scrubValue(String value) => value
    .replaceAll(_bearerPattern, 'Bearer $zfaRedactedMarker')
    .replaceAll(_jwtPattern, zfaRedactedMarker)
    .replaceAll(_emailPattern, zfaRedactedMarker)
    .replaceAll(_basicAuthPattern, 'Basic $zfaRedactedMarker')
    .replaceAllMapped(
      _urlQuerySecretPattern,
      (Match match) => '${match[1]!}$zfaRedactedMarker',
    );

/// Whether [value] still carries a credential-shaped substring.
bool _hasSensitiveValue(String value) =>
    _bearerPattern.hasMatch(value) ||
    _jwtPattern.hasMatch(value) ||
    _emailPattern.hasMatch(value) ||
    _basicAuthPattern.hasMatch(value) ||
    _urlQuerySecretPattern.hasMatch(value);

/// The redaction rules a flight recorder applies to every captured payload.
///
/// It is immutable: [withRedactedFields] returns a new policy and leaves the
/// receiver untouched, so one policy can be shared by every recorder in a
/// process while a single archetype's declaration stays local.
@immutable
final class ZfaPiiRedactionPolicy {
  /// The default recursion depth for [redact] and [assertRedacted].
  ///
  /// A payload nested deeper than this, or containing a cycle, fails closed
  /// ([redact] returns [zfaRedactedMarker], [assertRedacted] throws
  /// [StateError]) instead of recursing to a [StackOverflowError]. Private, so
  /// this change adds no public API beyond the mandated [assertRedacted]
  /// parameter.
  static const int _defaultMaxDepth = 64;

  /// Creates a policy matching [sensitiveKeyFragments] and honoring
  /// [redactedFieldsByType].
  const ZfaPiiRedactionPolicy({
    this.sensitiveKeyFragments = zfaDefaultSensitiveKeyFragments,
    this.redactedFieldsByType = const <String, Set<String>>{},
  });

  /// The normalized key fragments that mark a field sensitive.
  final Set<String> sensitiveKeyFragments;

  /// Redacted field names declared per archetype type name.
  ///
  /// The type name is the one a recorder stamps on the payload
  /// (`ZfaFlightRecord.name`, e.g. `ChargeIntent`); the field names are the
  /// archetype's `@ZorphyRedacted()` fields.
  final Map<String, Set<String>> redactedFieldsByType;

  /// A copy of this policy that also redacts [fields] for [typeName].
  ///
  /// A declaration replaces any earlier one for the same type, and the
  /// receiver keeps its own map.
  ZfaPiiRedactionPolicy withRedactedFields(
    String typeName,
    Set<String> fields,
  ) => ZfaPiiRedactionPolicy(
    sensitiveKeyFragments: sensitiveKeyFragments,
    redactedFieldsByType: <String, Set<String>>{
      ...redactedFieldsByType,
      typeName: fields,
    },
  );

  /// The fields declared redacted for [typeName], or the empty set.
  Set<String> redactedFieldsFor(String typeName) =>
      redactedFieldsByType[typeName] ?? const <String>{};

  /// Whether [key] names a sensitive field under this policy.
  bool isSensitiveKey(String key) {
    final normalized = _normalizeKey(key);
    return sensitiveKeyFragments.any(
      (fragment) => normalized.contains(_normalizeKey(fragment)),
    );
  }

  /// Returns [payload] with every sensitive entry redacted.
  ///
  /// Keys in [redactedFields] and sensitive keys are replaced wholesale by
  /// [zfaRedactedMarker]; every other value is walked recursively (maps and
  /// lists) and scrubbed (strings) so a token cannot hide one level down or
  /// inside a message. A cyclic or over-deep subtree fails closed
  /// to [zfaRedactedMarker] instead of overflowing the stack.
  Map<String, Object?> redact(
    Map<String, Object?> payload, {
    Set<String> redactedFields = const <String>{},
  }) => _redactMap(payload, redactedFields, depth: 0, active: <Object>{});

  Map<String, Object?> _redactMap(
    Map<String, Object?> value,
    Set<String> redactedFields, {
    int depth = 0,
    int maxDepth = _defaultMaxDepth,
    Set<Object>? active,
  }) {
    final activeSet = active ?? <Object>{};
    final redacted = <String, Object?>{};
    for (final entry in value.entries) {
      redacted[entry.key] =
          redactedFields.contains(entry.key) || isSensitiveKey(entry.key)
          ? zfaRedactedMarker
          : _redactValue(
              entry.value,
              redactedFields,
              depth: depth + 1,
              maxDepth: maxDepth,
              active: activeSet,
            );
    }
    return redacted;
  }

  Object? _redactValue(
    Object? value,
    Set<String> redactedFields, {
    int depth = 0,
    int maxDepth = _defaultMaxDepth,
    Set<Object>? active,
  }) {
    final activeSet = active ?? <Object>{};
    if (value is Map) {
      if (depth >= maxDepth || !activeSet.add(value)) {
        return zfaRedactedMarker;
      }
      try {
        return _redactMap(
          <String, Object?>{
            for (final entry in value.entries)
              entry.key.toString(): entry.value,
          },
          redactedFields,
          depth: depth + 1,
          maxDepth: maxDepth,
          active: activeSet,
        );
      } finally {
        activeSet.remove(value);
      }
    }
    if (value is List) {
      if (depth >= maxDepth || !activeSet.add(value)) {
        return zfaRedactedMarker;
      }
      try {
        return <Object?>[
          for (final element in value)
            _redactValue(
              element,
              redactedFields,
              depth: depth + 1,
              maxDepth: maxDepth,
              active: activeSet,
            ),
        ];
      } finally {
        activeSet.remove(value);
      }
    }
    if (value is String) return _scrubValue(value);
    return value;
  }

  /// Throws a [StateError] naming the first entry that survived redaction.
  ///
  /// [path] is the RFC 6901 pointer prefix of [payload] (e.g. `/bundle`), so a
  /// failure names the exact field: `/bundle/records/0/data/token`.
  /// [redactedFields] names additional fields (e.g. a type's
  /// `@ZorphyRedacted()` fields) that must hold the marker and are checked
  /// alongside the sensitive-key fragments. Cyclic and over-deep
  /// payloads throw [StateError] instead of overflowing the stack.
  void assertRedacted(
    Map<String, Object?> payload, {
    String path = '',
    Set<String> redactedFields = const <String>{},
  }) {
    final active = <Object>{};
    for (final entry in payload.entries) {
      _assertValue(
        entry.value,
        '$path/${_escapePointerToken(entry.key)}',
        key: entry.key,
        redactedFields: redactedFields,
        depth: 0,
        maxDepth: _defaultMaxDepth,
        active: active,
      );
    }
  }

  void _assertValue(
    Object? value,
    String path, {
    String? key,
    Set<String> redactedFields = const <String>{},
    int depth = 0,
    int maxDepth = _defaultMaxDepth,
    Set<Object>? active,
  }) {
    final activeSet = active ?? <Object>{};
    if (key != null &&
        (redactedFields.contains(key) || isSensitiveKey(key)) &&
        value != zfaRedactedMarker) {
      throw StateError(
        'unredacted sensitive field at $path: '
        '${value.runtimeType} is not $zfaRedactedMarker',
      );
    }
    if (value is String && _hasSensitiveValue(value)) {
      throw StateError('unredacted credential-shaped value at $path');
    }
    if (value is Map) {
      if (depth >= maxDepth || !activeSet.add(value)) {
        throw StateError(
          'unredacted payload exceeds maxDepth ($maxDepth) '
          'or contains a cycle at $path',
        );
      }
      try {
        for (final entry in value.entries) {
          _assertValue(
            entry.value,
            '$path/${_escapePointerToken(entry.key.toString())}',
            key: entry.key.toString(),
            redactedFields: redactedFields,
            depth: depth + 1,
            maxDepth: maxDepth,
            active: activeSet,
          );
        }
      } finally {
        activeSet.remove(value);
      }
      return;
    }
    if (value is List) {
      if (depth >= maxDepth || !activeSet.add(value)) {
        throw StateError(
          'unredacted payload exceeds maxDepth ($maxDepth) '
          'or contains a cycle at $path',
        );
      }
      try {
        for (var index = 0; index < value.length; index++) {
          _assertValue(
            value[index],
            '$path/$index',
            redactedFields: redactedFields,
            depth: depth + 1,
            maxDepth: maxDepth,
            active: activeSet,
          );
        }
      } finally {
        activeSet.remove(value);
      }
    }
  }
}
