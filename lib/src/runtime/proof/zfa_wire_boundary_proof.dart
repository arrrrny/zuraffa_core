import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';
import 'zfa_proof_harness.dart';
import 'zfa_proof_suite.dart';

/// The wire-boundary proof flow (ZFC-016).
///
/// Each seeded defect is a way a decode boundary can silently mis-handle a
/// payload — a type-corrupted field accepted, a violation returned without its
/// RFC 6901 field path, an unknown discriminator swallowed — observed through
/// the REAL [AppFailure.fromWire]. A flow whose probes cannot tell the defect
/// from the original has a gap the suite reports as a survivor.
final class ZfaWireBoundaryProof {
  /// Creates the flow.
  const ZfaWireBoundaryProof();

  /// The flow table, named `'wire-boundary'`.
  ZfaProofFlow flow() =>
      ZfaProofFlow('wire-boundary', ZfaProofHarness(mutants: _mutants));

  /// The seeded mutants, exposed so a unit test can pin each one's
  /// original-vs-mutant direction (not merely that the two differ).
  @visibleForTesting
  List<ZfaSeededMutant> get debugMutants => _mutants;

  /// The raw wire of each field-loss mutant, exposed so a test can pin that the
  /// boundary is fed JSON wire primitives (int micros / string URI) rather than
  /// live `Duration`/`Uri` objects (issue #669).
  @visibleForTesting
  List<Map<String, Object?>> get debugFieldLossWires => _mutants
      .whereType<_FieldLossMutant>()
      .map((mutant) => Map<String, Object?>.unmodifiable(mutant._wire))
      .toList();

  static final List<ZfaSeededMutant> _mutants =
      List<ZfaSeededMutant>.unmodifiable(<ZfaSeededMutant>[
        const _TypeCorruptionMutant(),
        const _DroppedPathMutant(),
        const _DiscriminatorFlipMutant(),
        // One per field the richer vocabulary added: a decode that loses the
        // field is the defect, and the probe reads the field back.
        _FieldLossMutant(
          id: 'WB-NET-STATUS',
          description: 'drops NetworkFailure.statusCode',
          wire: <String, Object?>{
            'kind': 'network_failure',
            'message': 'm',
            'isRetryable': true,
            'statusCode': 503,
          },
          probe: (failure) => (failure as NetworkFailure).statusCode,
        ),
        _FieldLossMutant(
          id: 'WB-NET-RETRY-AFTER',
          description: 'drops NetworkFailure.retryAfter',
          wire: <String, Object?>{
            'kind': 'network_failure',
            'message': 'm',
            'isRetryable': true,
            'retryAfter': 12000000, // 12s as wire micros, not a live Duration
          },
          probe: (failure) => (failure as NetworkFailure).retryAfter,
        ),
        _FieldLossMutant(
          id: 'WB-NET-REQUEST-URI',
          description: 'drops NetworkFailure.requestUri',
          wire: <String, Object?>{
            'kind': 'network_failure',
            'message': 'm',
            'isRetryable': true,
            'requestUri':
                'https://api.example.test/items', // wire string, not a live Uri
          },
          probe: (failure) => (failure as NetworkFailure).requestUri,
        ),
        _FieldLossMutant(
          id: 'WB-RATE-RETRY-AFTER',
          description: 'drops RateLimitFailure.retryAfter',
          wire: <String, Object?>{
            'kind': 'rate_limit_failure',
            'message': 'm',
            'isRetryable': true,
            'retryAfter': 30000000, // 30s as wire micros, not a live Duration
          },
          probe: (failure) => (failure as RateLimitFailure).retryAfter,
        ),
        _FieldLossMutant(
          id: 'WB-RATE-SCOPE',
          description: 'drops RateLimitFailure.scope',
          wire: <String, Object?>{
            'kind': 'rate_limit_failure',
            'message': 'm',
            'isRetryable': true,
            'scope': 'api.github.com',
          },
          probe: (failure) => (failure as RateLimitFailure).scope,
        ),
        _FieldLossMutant(
          id: 'WB-AUTH-PROVIDER',
          description: 'drops UnauthenticatedFailure.provider',
          wire: <String, Object?>{
            'kind': 'unauthenticated_failure',
            'message': 'm',
            'isRetryable': false,
            'provider': 'github',
          },
          probe: (failure) => (failure as UnauthenticatedFailure).provider,
        ),
        _FieldLossMutant(
          id: 'WB-AUTH-RENEWAL-HINT',
          description: 'drops UnauthenticatedFailure.renewalHint',
          wire: <String, Object?>{
            'kind': 'unauthenticated_failure',
            'message': 'm',
            'isRetryable': false,
            'renewalHint': 'gh auth login',
          },
          probe: (failure) => (failure as UnauthenticatedFailure).renewalHint,
        ),
      ]);
}

/// Folds a boundary result into the observable payload the probes compare:
/// whether it was accepted, the decoded retryability, and the JSON-Pointer /
/// actual text of every violation.
Map<String, Object?> _summarize(ZorphyBoundaryResult<AppFailure> result) =>
    <String, Object?>{
      'ok': result.isOk,
      'isRetryable': result is BoundaryOk<AppFailure>
          ? result.value.isRetryable
          : null,
      'paths': result is BoundaryErr<AppFailure>
          ? result.violations.map((violation) => violation.path).toList()
          : const <String>[],
      'actuals': result is BoundaryErr<AppFailure>
          ? result.violations.map((violation) => violation.actual).toList()
          : const <String>[],
    };

/// A type-corrupted field (an `int` where a `String` message is required) must
/// be rejected at the boundary, not accepted. The original (valid message) must
/// itself decode green, or a kill here would be a false one (issue #669).
final class _TypeCorruptionMutant implements ZfaBaselineMutant {
  const _TypeCorruptionMutant();

  @override
  bool Function(Map<String, Object?> original) get baseline =>
      (original) => original['ok'] == true;

  @override
  String get id => 'WB-TYPE';

  @override
  String get description => 'accepts an int where a String message is required';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    final corrupted = variant == ZfaMutantVariant.mutant;
    return _summarize(
      AppFailure.fromWire(<String, Object?>{
        'kind': 'network_failure',
        'message': corrupted ? 42 : 'm',
        'isRetryable': false,
      }),
    );
  }
}

/// A violation must keep its RFC 6901 field path; a boundary that strips the
/// pointer collapses every diagnostic to a generic error.
final class _DroppedPathMutant implements ZfaSeededMutant {
  const _DroppedPathMutant();

  @override
  String get id => 'WB-PATH';

  @override
  String get description => 'returns a violation with the field path stripped';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    final summary = _summarize(
      AppFailure.fromWire(<String, Object?>{
        'kind': 'network_failure',
        'message': 42,
        'isRetryable': false,
      }),
    );
    if (variant == ZfaMutantVariant.mutant) {
      summary['paths'] = const <String>[];
    }
    return summary;
  }
}

/// An unknown discriminator must be rejected with a `/kind` violation; a
/// dispatch that swallows it into a default variant mis-types the failure. The
/// original must reject the unknown kind with a `/kind` path, or a kill here
/// would be a false one (issue #669).
final class _DiscriminatorFlipMutant implements ZfaBaselineMutant {
  const _DiscriminatorFlipMutant();

  @override
  bool Function(Map<String, Object?> original) get baseline => (original) {
    final paths = original['paths'];
    return original['ok'] == false && paths is List && paths.contains('/kind');
  };

  @override
  String get id => 'WB-KIND';

  @override
  String get description =>
      'accepts an unknown discriminator instead of reporting the kind';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    if (variant == ZfaMutantVariant.mutant) {
      return const <String, Object?>{
        'ok': true,
        'isRetryable': false,
        'paths': <String>[],
        'actuals': <String>[],
      };
    }
    return _summarize(AppFailure.fromWire(<String, Object?>{'kind': 'nope'}));
  }
}

/// A field a decode boundary silently drops: the probe reads it back from the
/// decoded failure, and the mutant variant reports it as `null`.
final class _FieldLossMutant implements ZfaSeededMutant {
  _FieldLossMutant({
    required this.id,
    required this.description,
    required Map<String, Object?> wire,
    required this.probe,
  }) : _wire = Map<String, Object?>.unmodifiable(wire);

  @override
  final String id;

  @override
  final String description;

  final Map<String, Object?> _wire;
  final Object? Function(AppFailure failure) probe;

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    final decoded = AppFailure.fromWire(_wire).valueOrNull;
    return <String, Object?>{
      'ok': decoded != null,
      'field': decoded == null || variant == ZfaMutantVariant.mutant
          ? null
          : probe(decoded),
    };
  }
}
