part of 'zfa_sync_outbox.dart';

/// How a divergent three-way merge is resolved: which side's value wins the
/// overlapping paths, or whether the flush aborts (ZFC-013, #79 ruling Q10).
enum ZfaConflictStrategy {
  /// Disjoint field changes compose automatically via `ZorphyPatch.compose`
  /// (`remote` first, then `local`, so the local value wins the overlap).
  localWins,

  /// Disjoint field changes compose automatically; the remote value wins the
  /// overlap (`local` first, then `remote`).
  remoteWins,

  /// Any overlapping key set to different values is reported as a
  /// [ZfaSyncConflict] beside the drain and left queued; the other keys still
  /// merge and push.
  failOnConflict,
}

/// One key whose queued patch diverged from the remote patch under
/// [ZfaConflictStrategy.failOnConflict] (issue #230).
///
/// It is the payload a conflict used to discard: the key, both patches and the
/// conflicting JSON pointers, so a coordinator can publish a typed conflict
/// reaction instead of parsing a failure message. Hand-written for the same
/// reason as [ZfaOutboxDrain]: [local] and [remote] are `ZorphyPatch`es,
/// behaviour objects the wire codec cannot encode, so the conflict travels
/// through an in-process seam rather than the failure type.
final class ZfaSyncConflict<T extends ZorphyEntityBase<K>, K> {
  /// The entity key both patches apply to.
  final K key;

  /// The queued patch the drain would have pushed.
  final ZorphyPatch<T> local;

  /// The remote patch it diverged from.
  final ZorphyPatch<T> remote;

  /// The overlapping JSON pointers the two sides set to different values, in
  /// stable sorted order.
  final List<String> conflictingPaths;

  const ZfaSyncConflict({
    required this.key,
    required this.local,
    required this.remote,
    required this.conflictingPaths,
  });

  /// The typed failure this conflict reaches the caller as.
  ///
  /// Derived from [conflictingPaths], never parsed back out of a message, so a
  /// caller that still branches on the failure sees the same
  /// `ConflictFailure` the merge produced before the conflict was reported
  /// beside the drain.
  AppFailure get failure => ConflictFailure.fromTrusted(
    message: 'Three-way merge conflict on: ${conflictingPaths.join(', ')}',
    code: 'sync.conflict',
    isRetryable: false,
  );
}
