import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../profile/zfa_profile_scope.dart';
import '../store/zfa_principal_key.dart';
import '../../runtime/proof/zfa_deep_equals.dart';

part 'zfa_sync_outbox.zorphy.dart';

part 'zfa_outbox_storage.dart';
part 'zfa_sync_conflict.dart';
part 'zfa_outbox_codec.dart';
part 'zfa_sync_drain.dart';
part 'zfa_sync_outbox/zfa_sync_outbox_class.dart';

/// A type-erased, durable sync-outbox entry as the storage seam sees it
/// (ZFC-023, #79 ruling row 3).
///
/// [ZfaOutboxStorage] operates on this non-generic record so one storage
/// backend serves every entity type; the typed [ZfaSyncOutbox] bridges typed
/// keys and `ZorphyPatch<T>` through a [ZfaOutboxCodec] without touching
/// Layer 0's `ZorphyEntityDescriptor`.
///
/// [entityKeyWire] is a map, never a bare scalar, so the wire validation is
/// strict and dynamic-free: a single-field key encodes as
/// `<String, Object?>{'id': k}` through `ZfaOutboxCodec.encodeKey`.
///
/// The retry state (#110) — [attemptCount], [nextRetryAtMillis] and
/// [lastError] — was added after the type was already published on the
/// `8.0.0-dev.N` line, and [attemptCount] is a required wire field. A row a
/// previous release persisted carries none of the three, so decoding it
/// straight through the generated `fromWire` is a `BoundaryErr` and the queued
/// local patches are lost with it; decode through [zfaDecodeOutboxEntry], which
/// reads the absent attempts as `0` (an un-attempted row is due immediately).
@ZorphyValue()
@immutable
class $ZfaOutboxEntry {
  final String entryId;
  final String entityType;
  final Map<String, Object?> entityKeyWire;
  final String requestId;
  final Map<String, Object?> patchWire;
  final int createdAtMillis;
  final int attemptCount;
  final int? nextRetryAtMillis;
  final String? lastError;

  const $ZfaOutboxEntry({
    required this.entryId,
    required this.entityType,
    required this.entityKeyWire,
    required this.requestId,
    required this.patchWire,
    required this.createdAtMillis,
    this.attemptCount = 0,
    this.nextRetryAtMillis,
    this.lastError,
  });
}

/// Decodes one persisted [ZfaOutboxEntry], defaulting the retry state (#110)
/// that a row persisted by an earlier release does not carry.
///
/// `nextRetryAtMillis` and `lastError` are already optional on the wire, but
/// `attemptCount` is required by the generated `fromWire`, so a legacy row (no
/// `attemptCount` key) decodes as `BoundaryErr` — and a backend that answers
/// its `readPending` with that error throws away every patch the row was
/// carrying. A row that records no attempts has attempted zero times: its
/// absent count is `0` and it is due immediately, which is exactly what the
/// defaulting below says.
///
/// A [ZfaOutboxStorage] backend decodes its rows through this function instead
/// of the generated `fromWire`; [InMemoryOutboxStorage] holds objects rather
/// than wire maps and is unaffected.
ZorphyBoundaryResult<ZfaOutboxEntry> zfaDecodeOutboxEntry(
  Map<String, Object?> wire,
) => wire.containsKey('attemptCount')
    ? ZfaOutboxEntry.fromWire(wire)
    : ZfaOutboxEntry.fromWire(<String, Object?>{...wire, 'attemptCount': 0});

/// One profile's queue inside an [InMemoryOutboxStorage].
final class _OutboxState {
  final Map<String, ZfaOutboxEntry> pending = <String, ZfaOutboxEntry>{};
  final Map<String, Map<String, String>> entryIdByKey =
      <String, Map<String, String>>{};
  final Set<String> delivered = <String>{};
  String? cursor;
}

/// The profile namespace of any [ZfaOutboxStorage] (issue #345).
///
/// A storage that implements [ZfaProfileScoped] partitions its state by
/// namespace; one that does not is a single root namespace and refuses any
/// other profile instead of silently sharing its records.
extension ZfaOutboxStorageProfiles on ZfaOutboxStorage {
  /// The namespace this storage is bound to, [ZfaProfileScope.root] when it
  /// does not opt into profiles.
  ZfaProfileScope get profileScope =>
      zfaProfiled<ZfaOutboxStorage>(this)?.profileScope ?? ZfaProfileScope.root;

  /// An isolated handle over [scope], or this storage when it does not opt
  /// into profiles.
  ///
  /// Throws an [UnsupportedError] for a non-opting storage asked for a
  /// non-root profile: sharing one record set between two profiles is the
  /// leak this contract exists to prevent.
  ZfaOutboxStorage forProfile(ZfaProfileScope scope) {
    final scoped = zfaProfiled<ZfaOutboxStorage>(this);
    if (scoped != null) return scoped.forProfile(scope);
    if (scope == ZfaProfileScope.root) return this;
    throw UnsupportedError(
      'ZfaOutboxStorage $runtimeType does not support profiles',
    );
  }
}
