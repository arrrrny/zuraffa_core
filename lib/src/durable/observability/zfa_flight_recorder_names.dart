part of 'zfa_flight_recorder.dart';

/// The stable identity of [failure] for redaction-policy lookups.
///
/// The runtime type name is renamed by `--obfuscate`, so a policy keyed by
/// the archetype name would match nothing in a release build and export every
/// declared field raw. The sealed union's variants map to their stable
/// archetype names here; the exhaustive switch fails to compile if a variant
/// is added, so the tag cannot silently drift from the union.
@visibleForTesting
String zfaStableFailureName(AppFailure failure) => switch (failure) {
  NetworkFailure() => 'NetworkFailure',
  RateLimitFailure() => 'RateLimitFailure',
  TimeoutFailure() => 'TimeoutFailure',
  BoundaryViolationFailure() => 'BoundaryViolationFailure',
  CancelledFailure() => 'CancelledFailure',
  InterruptedFailure() => 'InterruptedFailure',
  ConflictFailure() => 'ConflictFailure',
  NotFoundFailure() => 'NotFoundFailure',
  PolicyDeniedFailure() => 'PolicyDeniedFailure',
  UnauthenticatedFailure() => 'UnauthenticatedFailure',
  StorageFailure() => 'StorageFailure',
  UnexpectedFailure() => 'UnexpectedFailure',
  SyncCursorRejectedFailure() => 'SyncCursorRejectedFailure',
  CompositeAbortFailure() => 'CompositeAbortFailure',
};

/// The stable identity of [intent] for redaction-policy lookups.
///
/// The runtime type name is renamed by `--obfuscate` and embeds generic
/// arguments, so a policy keyed by it would match nothing in a release build
/// and export every declared field raw. [ZorphyIntentBase] carries no members
/// (hard rule #1041) and intents are open, so the generated descriptor's
/// `typeName` is not reachable from the base type; the intent's stable wire
/// discriminator is the runtimeType-free identity available on the base. Fails
/// closed rather than fall back to the runtime type.
String _zfaStableIntentName(ZorphyIntentBase intent) {
  final discriminator = intent.toWire()['kind'];
  if (discriminator is String && discriminator.isNotEmpty) {
    return discriminator;
  }
  throw StateError(
    'ZfaFlightRecorder.recordIntent: intent has no stable wire discriminator '
    'and no explicit `name`; the runtime type is not stable under obfuscation '
    'and must not be used as a redaction key.',
  );
}
