import 'dart:collection';
import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/connectivity/zfa_connectivity_service.dart';
import '../../runtime/context/zfa_clock.dart';
import '../../runtime/context/zfa_market_context.dart';
import '../../runtime/context/zfa_virtual_clock.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/app_failure_extensions.dart';
import '../../runtime/failure/json_safety.dart';
import '../../runtime/service/telemetry_record.dart';
import '../canonical_json.dart';
import 'zfa_flight_record.dart';
import 'zfa_incident_bundle.dart';
import 'zfa_pii_redaction.dart';

/// A persistence seam for a flight recorder's ring buffer (issue #351).
///
/// The recorder owns the bounding policy (entry and byte caps); the archive
/// only stores what it is handed, so a disk-backed implementation is a plain
/// adapter and the kernel stays free of `dart:io` (AGENTS.md effect-domain
/// layout). [read] returns the last persisted ring, oldest first.
abstract interface class ZfaFlightRecorderArchive {
  /// The persisted ring, oldest first.
  List<ZfaFlightRecord> read();

  /// Replaces the persisted ring with [records].
  void write(List<ZfaFlightRecord> records);

  /// Drops everything persisted.
  void clear();
}

/// The in-memory [ZfaFlightRecorderArchive] used by proofs and tests.
///
/// It keeps its own copy of every written list, so a caller mutating the list
/// it passed cannot rewrite the archive behind the recorder's back.
final class InMemoryFlightRecorderArchive implements ZfaFlightRecorderArchive {
  List<ZfaFlightRecord> _records = const <ZfaFlightRecord>[];

  @override
  List<ZfaFlightRecord> read() => List<ZfaFlightRecord>.unmodifiable(_records);

  @override
  void write(List<ZfaFlightRecord> records) {
    _records = List<ZfaFlightRecord>.of(records);
  }

  @override
  void clear() {
    _records = const <ZfaFlightRecord>[];
  }
}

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

/// A bounded, PII-redacted flight recorder for production incidents
/// (issue #351).
///
/// It is a ring buffer with two independent caps: [maxEntries] bounds the count
/// and [maxBytes] the UTF-8 size of the canonical JSON of every record. When a
/// new record pushes the buffer past a cap, the oldest entries are evicted and
/// counted in [droppedRecords] until it fits again. The newest record is always
/// kept, even when it alone exceeds [maxBytes] — losing the record that
/// explains the incident is worse than exceeding a soft byte bound.
///
/// Every captured payload goes through [redaction] before it is stored
/// ([ZfaPiiRedactionPolicy]), so the buffer and the bundle it exports never
/// hold a raw token or PII value. The timeline is stamped by [clock], which a
/// proof pins to a `ZfaVirtualClock` for deterministic replay.
///
/// The recorder is not an event bus: it is written to explicitly at the seams
/// that already know something happened (a use case ran, a failure escaped, a
/// span closed), and [export] freezes the current ring into one
/// [ZfaIncidentBundle].
final class ZfaFlightRecorder {
  /// Creates a recorder bounding its ring by [maxEntries] and [maxBytes].
  ///
  /// Both caps must be positive. A [archive] that already holds a ring
  /// restores it (oldest first), continues its sequence numbering, replays the
  /// captured verdict state — [connectivity], [marketContext] and
  /// [storeRevisions] — from the surviving ring (#689), and is re-bounded by
  /// the caps like any live append. [connectivity] is the state reported until
  /// a transition is recorded.
  ZfaFlightRecorder({
    required this.clock,
    required this.maxEntries,
    required this.maxBytes,
    this.redaction = const ZfaPiiRedactionPolicy(),
    this.archive,
    ZfaConnectivityState initialConnectivity = ZfaConnectivityState.offline,
  }) : _connectivity = initialConnectivity {
    if (maxEntries < 1) {
      throw ArgumentError.value(
        maxEntries,
        'maxEntries',
        'must allow at least one entry',
      );
    }
    if (maxBytes < 1) {
      throw ArgumentError.value(
        maxBytes,
        'maxBytes',
        'must allow at least one byte',
      );
    }
    for (final record in archive?.read() ?? const <ZfaFlightRecord>[]) {
      final size = _sizeOf(record);
      _records.add((record, size));
      _byteSize += size;
      if (record.sequence >= _sequence) {
        _sequence = record.sequence + 1;
      }
    }
    _trim();
    _restoreCapturedState();
    _persist();
  }

  /// The time source every record is stamped from.
  final ZfaClock clock;

  /// The maximum number of records the ring holds.
  final int maxEntries;

  /// The maximum canonical-JSON byte size the ring holds.
  final int maxBytes;

  /// The redaction rules applied to every captured payload.
  final ZfaPiiRedactionPolicy redaction;

  /// The optional persistence seam mirroring the ring.
  final ZfaFlightRecorderArchive? archive;

  /// How many appends may accumulate before the archive mirror is rewritten.
  ///
  /// [ZfaFlightRecorderArchive.write] takes the whole ring, so persisting on
  /// every append makes a long-lived recorder quadratic in its own bound.
  /// [export] and [clear] always flush; in between, the mirror is at most this
  /// many records behind, which a restore tolerates.
  static const int _archiveFlushThreshold = 16;
  final Queue<(ZfaFlightRecord, int)> _records =
      Queue<(ZfaFlightRecord, int)>();
  final Map<String, String> _storeRevisions = <String, String>{};
  int _byteSize = 0;
  int _sequence = 0;
  int _dropped = 0;
  int _pendingArchiveWrites = 0;
  ZfaConnectivityState _connectivity;
  ZfaMarketContext? _marketContext;

  /// The number of records currently in the ring.
  int get entryCount => _records.length;

  /// The UTF-8 size of the ring's canonical JSON payloads.
  int get byteSize => _byteSize;

  /// How many records the ring evicted since it was created or cleared.
  int get droppedRecords => _dropped;

  /// The sequence number the next record will carry.
  int get nextSequence => _sequence;

  /// The last recorded connectivity state.
  ZfaConnectivityState get connectivity => _connectivity;

  /// The last recorded market context, or `null` before one is captured.
  ZfaMarketContext? get marketContext => _marketContext;

  /// The store revision hashes recorded so far.
  Map<String, String> get storeRevisions =>
      Map<String, String>.unmodifiable(_storeRevisions);

  /// The ring's records, oldest first.
  List<ZfaFlightRecord> get records =>
      List<ZfaFlightRecord>.unmodifiable(_records.map((entry) => entry.$1));

  /// Captures a redacted intent envelope.
  ///
  /// The intent's wire form is redacted by [redaction]: fields declared for
  /// the record's name, plus [redactedFields] when the caller knows the
  /// archetype's `@ZorphyRedacted()` set. The record name is [name] when
  /// given, else the intent's stable archetype discriminator (see the private
  /// `_zfaStableIntentName` helper).
  ///
  /// The runtime type name is not a stable identity: obfuscation renames
  /// types and a generic intent embeds its type arguments, so a bundle
  /// exported from a release build may register no decoder when it is
  /// replayed later and a redaction policy keyed by it would match nothing.
  /// The default is therefore the stable discriminator, never the runtime
  /// type; a caller that needs a specific key passes [name] explicitly, and
  /// an intent with neither a discriminator nor [name] fails closed.
  ZfaFlightRecord recordIntent(
    ZorphyIntentBase intent, {
    required String traceId,
    String? spanId,
    Set<String>? redactedFields,
    String? name,
  }) {
    final effectiveName = name ?? _zfaStableIntentName(intent);
    return _append(
      kind: ZfaFlightRecordKind.intent,
      name: effectiveName,
      traceId: traceId,
      spanId: spanId,
      data: redaction.redact(
        intent.toWire(),
        redactedFields: <String>{
          ...redaction.redactedFieldsFor(effectiveName),
          ...?redactedFields,
        },
      ),
    );
  }

  /// Captures a failure's redacted wire form.
  ///
  /// The record name is [name] when given, else the failure's stable archetype
  /// name ([zfaStableFailureName]); the runtime type is never used because
  /// obfuscation renames it and a policy keyed by it would match nothing.
  ZfaFlightRecord recordFailure(
    AppFailure failure, {
    required String traceId,
    String? spanId,
    String? name,
  }) {
    final effectiveName = name ?? zfaStableFailureName(failure);
    return _append(
      kind: ZfaFlightRecordKind.failure,
      name: effectiveName,
      traceId: traceId,
      spanId: spanId,
      data: redaction.redact(
        failure.toWire(),
        redactedFields: redaction.redactedFieldsFor(effectiveName),
      ),
    );
  }

  /// Captures one telemetry record (span, metric or event).
  ///
  /// Its own trace/span identity is kept and its attributes are redacted like
  /// every other payload; the record is stamped with the recorder's clock, not
  /// the event's timestamp (the event's own instant survives inside its wire
  /// form), so the timeline stays monotonic by construction.
  ZfaFlightRecord recordTelemetry(TelemetryRecord record) => _append(
    kind: ZfaFlightRecordKind.telemetry,
    name: record.name,
    traceId: record.traceId,
    spanId: record.spanId,
    data: redaction.redact(
      record.toWire(),
      redactedFields: redaction.redactedFieldsFor('TelemetryRecord'),
    ),
  );

  /// Captures a cold-start boot milestone.
  ZfaFlightRecord recordBootMilestone(
    String milestone, {
    String traceId = '',
    Map<String, Object?> data = const <String, Object?>{},
  }) => _append(
    kind: ZfaFlightRecordKind.boot,
    name: milestone,
    traceId: traceId,
    data: redaction.redact(data),
  );

  /// Captures the market context and keeps it for [export].
  ZfaFlightRecord recordMarketContext(ZfaMarketContext market) {
    _marketContext = market;
    return _append(
      kind: ZfaFlightRecordKind.market,
      name: 'market.${market.countryCode}',
      traceId: '',
      data: redaction.redact(
        market.toWire(),
        redactedFields: redaction.redactedFieldsFor('ZfaMarketContext'),
      ),
    );
  }

  /// Captures a connectivity transition and keeps it for [export].
  ZfaFlightRecord recordConnectivity(ZfaConnectivityState state) {
    _connectivity = state;
    return _append(
      kind: ZfaFlightRecordKind.connectivity,
      name: 'connectivity.${state.name}',
      traceId: '',
      data: <String, Object?>{'state': state.name},
    );
  }

  /// Captures a store revision hash and keeps it for [export].
  ///
  /// The revision is scrubbed by [redaction] before it is stored — a revision
  /// string can carry a credential-shaped substring — and the scrubbed value
  /// is what [export] reports, so the bundle never carries a raw revision.
  ZfaFlightRecord recordStoreRevision(String store, String revision) {
    final data = _redactedStoreRevision(store, revision);
    _storeRevisions[store] = data['revision']! as String;
    return _append(
      kind: ZfaFlightRecordKind.storeRevision,
      name: 'store.$store',
      traceId: '',
      data: data,
    );
  }

  /// Freezes the ring and the captured context into one incident bundle.
  ///
  /// [failure] is the failure that triggered the export, when there is one;
  /// it is redacted like every other captured payload before it enters the
  /// bundle, so the artifact never carries a raw token or PII value. The
  /// [marketContext] is redacted the same way and round-tripped through
  /// `ZfaMarketContext.fromWire`; a wire that will not decode after
  /// redaction is dropped rather than exported raw (safe fallback). [appVersion]
  /// and [bootId] identify the build and the process boot.
  ///
  /// Flushes the archive mirror first: an export is the one moment the ring is
  /// known to matter.
  ZfaIncidentBundle export({
    required String appVersion,
    String? bootId,
    AppFailure? failure,
  }) {
    _persist();
    return ZfaIncidentBundle.fromTrusted(
      schemaVersion: zfaIncidentBundleSchemaVersion,
      createdAt: clock.now,
      appVersion: appVersion,
      bootId: bootId,
      clockEpoch: _clockEpoch,
      connectivity: _connectivity.name,
      marketContext: _redactedMarketContext(),
      storeRevisions: Map<String, String>.unmodifiable(_storeRevisions),
      failure: _redactedFailure(failure),
      droppedRecords: _dropped,
      records: List<ZfaFlightRecord>.unmodifiable(
        _records.map((entry) => entry.$1),
      ),
    );
  }

  /// Empties the ring, the captured context, the counters and the archive.
  void clear() {
    _records.clear();
    _byteSize = 0;
    _dropped = 0;
    _sequence = 0;
    _marketContext = null;
    _connectivity = ZfaConnectivityState.offline;
    _storeRevisions.clear();
    _pendingArchiveWrites = 0;
    archive?.clear();
  }

  /// The replay epoch: a virtual clock's own epoch, else the oldest surviving
  /// record's instant (the clock's current instant when the ring is empty).
  ///
  /// The export instant is not an epoch for a wall clock: every record was
  /// stamped before it, so a replay starting there sees a negative delta per
  /// record, clamps them all to zero, reports the timeline as non-monotonic
  /// and loses the recorded span.
  DateTime get _clockEpoch {
    final clock = this.clock;
    if (clock is ZfaVirtualClock) return clock.epoch;
    return _records.isEmpty ? clock.now : _records.first.$1.timestamp;
  }

  /// [failure] with [redaction] applied to its wire form, or `null` when
  /// [failure] is null.
  ///
  /// The bundle carries the same guarantee as the timeline: no raw token or
  /// PII value. The redacted wire is decoded through
  /// [appFailureFromWireChecked], which rejects a non-JSON
  /// [InterruptedFailure.partialOutput]; when the redacted wire no longer
  /// decodes — a non-string field redacted to a string, say — the incident
  /// keeps a redacted [AppFailure.unexpected] fallback carrying the original
  /// traceId, code and scrubbed message instead of dropping the root cause to
  /// `null`.
  AppFailure? _redactedFailure(AppFailure? failure) {
    if (failure == null) return null;
    final name = zfaStableFailureName(failure);
    final redacted = redaction.redact(
      failure.toWire(),
      redactedFields: redaction.redactedFieldsFor(name),
    );
    final decoded = appFailureFromWireChecked(redacted);
    final redactedFields = redaction.redactedFieldsFor(name);
    return decoded.fold(
      (value) => value,
      (_) => AppFailure.unexpected(
        message: redactedFields.contains('message')
            ? zfaRedactedMarker
            : redaction.redact(<String, Object?>{
                    'message': failure.message,
                  })['message']!
                  as String,
        traceId: failure.traceId,
        code: failure.code,
      ),
    );
  }

  ZfaFlightRecord _append({
    required ZfaFlightRecordKind kind,
    required String name,
    required String traceId,
    String? spanId,
    required Map<String, Object?> data,
  }) {
    zfaCheckJsonValue(data, path: '/data');
    final record = ZfaFlightRecord.fromTrusted(
      sequence: _sequence,
      kind: kind,
      timestamp: clock.now,
      traceId: traceId,
      spanId: spanId,
      name: name,
      data: data,
    );
    _sequence++;
    final size = _sizeOf(record);
    _records.add((record, size));
    _byteSize += size;
    _trim();
    _markArchiveDirty();
    return record;
  }

  void _trim() {
    while (_records.length > maxEntries ||
        (_byteSize > maxBytes && _records.length > 1)) {
      final (removed, removedSize) = _records.removeFirst();
      _byteSize -= removedSize;
      _dropped++;
    }
  }

  void _markArchiveDirty() {
    _pendingArchiveWrites++;
    if (_pendingArchiveWrites >= _archiveFlushThreshold) {
      _persist();
    }
  }

  void _persist() {
    // Reset the window only once the mirror accepted the write: a throwing
    // archive leaves the pending appends counted, so the next append retries
    // the flush instead of waiting another full window.
    archive?.write(List<ZfaFlightRecord>.of(_records.map((entry) => entry.$1)));
    _pendingArchiveWrites = 0;
  }

  int _sizeOf(ZfaFlightRecord record) =>
      utf8.encode(zfaCanonicalJson(record.toWire())).length;

  /// Rebuilds the captured verdict state from the surviving ring (#689).
  ///
  /// A restart must not lose the state the ring already records: the last
  /// connectivity record, the last market context and the store revisions are
  /// replayed here, after [_trim], so only records the ring still holds can
  /// restore a value. Each record is redacted the same way the record path
  /// redacts, so an archive written before the redaction fix still restores a
  /// redacted view and a redaction is idempotent on an already-redacted one.
  /// A record that will not decode is skipped — a corrupt entry must not fail
  /// startup or evict a good record. A storeRevision record written before the
  /// redaction fix holds the raw revision in the ring: it is rebuilt with the
  /// redacted revision and swapped into the ring after the loop, and the
  /// constructor's trailing `_persist()` mirrors the healed ring, so [export]
  /// and a later restart never carry a raw legacy revision.
  void _restoreCapturedState() {
    // Positions of the storeRevision records holding a raw pre-fix revision:
    // the restored map is redacted, but [export] emits the ring as-is, so the
    // records must be healed too. Collected here and swapped in after the
    // loop — the queue must not be mutated mid-iteration.
    final healed = <int, (ZfaFlightRecord, int)>{};
    var index = 0;
    for (final entry in _records) {
      final record = entry.$1;
      switch (record.kind) {
        case ZfaFlightRecordKind.connectivity:
          final state = _connectivityFromWire(record.data);
          if (state != null) _connectivity = state;
        case ZfaFlightRecordKind.market:
          final market = _marketFromWire(record.data);
          if (market != null) _marketContext = market;
        case ZfaFlightRecordKind.storeRevision:
          final store = record.data['store'];
          final revision = record.data['revision'];
          if (store is String && revision is String) {
            final redacted = _redactedStoreRevision(store, revision);
            _storeRevisions[store] = redacted['revision']! as String;
            if (redacted['revision'] != revision) {
              final healedRecord = ZfaFlightRecord.fromTrusted(
                sequence: record.sequence,
                kind: record.kind,
                timestamp: record.timestamp,
                traceId: record.traceId,
                spanId: record.spanId,
                name: record.name,
                data: redacted,
              );
              healed[index] = (healedRecord, _sizeOf(healedRecord));
            }
          }
        case ZfaFlightRecordKind.boot:
        case ZfaFlightRecordKind.telemetry:
        case ZfaFlightRecordKind.intent:
        case ZfaFlightRecordKind.failure:
          break;
      }
      index++;
    }
    if (healed.isEmpty) return;
    final current = _records.toList();
    final rebuilt = <(ZfaFlightRecord, int)>[
      for (var i = 0; i < current.length; i++) healed.remove(i) ?? current[i],
    ];
    _records
      ..clear()
      ..addAll(rebuilt);
    _byteSize = rebuilt.fold<int>(0, (sum, entry) => sum + entry.$2);
  }

  /// The connectivity state named by [data], or `null` when the wire names no
  /// known state — the recorder keeps its [initialConnectivity] then, the same
  /// safe answer the bundle's [ZfaIncidentBundleConnectivity.connectivityState]
  /// gives for an unknown name.
  ZfaConnectivityState? _connectivityFromWire(Map<String, Object?> data) {
    final state = data['state'];
    if (state is! String) return null;
    for (final candidate in ZfaConnectivityState.values) {
      if (candidate.name == state) return candidate;
    }
    return null;
  }

  /// The market context encoded by the redacted [data] wire, or `null` when it
  /// will not decode: the redaction is applied first so an archive written by
  /// an older recorder restores a redacted view, and the round-trip's safe
  /// fallback is `null` (the caller keeps its previous value) rather than a
  /// context that fails the boundary.
  ZfaMarketContext? _marketFromWire(Map<String, Object?> data) {
    final redacted = redaction.redact(
      data,
      redactedFields: redaction.redactedFieldsFor('ZfaMarketContext'),
    );
    return ZfaMarketContext.fromWire(redacted)
        .fold((market) => market, (_) => null);
  }

  /// [revision] scrubbed by [redaction], in the record's `{'store', 'revision'}`
  /// wire shape. The single redaction path for a store revision: the recorder
  /// stores this value and [export] reports it, so the bundle and the ring
  /// always agree.
  Map<String, Object?> _redactedStoreRevision(String store, String revision) =>
      redaction.redact(<String, Object?>{'store': store, 'revision': revision});

  /// [_marketContext] redacted by [redaction] and round-tripped through
  /// `ZfaMarketContext.fromWire`, or `null` when there is no context or the
  /// redacted wire will not decode (dropped rather than exported raw — the
  /// safe fallback; the fields are redacted under the same key the record path
  /// uses, so a live export matches the ring record).
  ZfaMarketContext? _redactedMarketContext() {
    final market = _marketContext;
    if (market == null) return null;
    final redacted = redaction.redact(
      market.toWire(),
      redactedFields: redaction.redactedFieldsFor('ZfaMarketContext'),
    );
    return ZfaMarketContext.fromWire(redacted)
        .fold((value) => value, (_) => null);
  }
}
