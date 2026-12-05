import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core/runtime.dart';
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

  static final List<ZfaSeededMutant> _mutants =
      List<ZfaSeededMutant>.unmodifiable(<ZfaSeededMutant>[
        const _TypeCorruptionMutant(),
        const _DroppedPathMutant(),
        const _DiscriminatorFlipMutant(),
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
/// be rejected at the boundary, not accepted.
final class _TypeCorruptionMutant implements ZfaSeededMutant {
  const _TypeCorruptionMutant();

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
/// dispatch that swallows it into a default variant mis-types the failure.
final class _DiscriminatorFlipMutant implements ZfaSeededMutant {
  const _DiscriminatorFlipMutant();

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
