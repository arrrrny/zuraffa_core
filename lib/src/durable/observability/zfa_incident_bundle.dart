import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/connectivity/zfa_connectivity_service.dart';
import '../../runtime/context/zfa_market_context.dart';
import '../../runtime/failure/app_failure.dart';
import '../canonical_json.dart';
import 'zfa_flight_record.dart';

part 'zfa_incident_bundle.zorphy.dart';

/// The schema tag written into every exported `.zfa.trace.json` artifact.
///
/// A bundle is a long-lived artifact: it is attached to issues and replayed
/// months later, so the version is explicit and a reader refuses what it does
/// not understand instead of guessing.
const String zfaIncidentBundleSchemaVersion = 'zfa.trace.v1';

/// One self-contained incident trace: the canonical replayable artifact of a
/// `ZfaFlightRecorder` (issue #351).
///
/// It carries both halves of a reproduction:
///
/// - the **timeline** ([records]) — redacted intents, failures, telemetry
///   spans, boot milestones, market/connectivity/store context, each stamped
///   by the recorder's clock;
/// - the **verdict state** at export ([failure], [storeRevisions],
///   [marketContext], [connectivity], [droppedRecords]) plus the clock's
///   [clockEpoch], so a replay can rebuild the exact virtual time base instead
///   of starting from the wall clock.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): it crosses the
/// persistence boundary as canonical JSON, so equality, `copyWith`, lenses
/// and the wire codec are generated from the fields below, never hand-written.
@ZorphyValue()
@immutable
abstract class $ZfaIncidentBundle {
  /// The artifact schema tag; always [zfaIncidentBundleSchemaVersion] today.
  final String schemaVersion;

  /// When the bundle was exported, on the recorder's clock.
  final DateTime createdAt;

  /// The application version that produced the trace.
  final String appVersion;

  /// The process boot identity, when the host supplied one.
  final String? bootId;

  /// The epoch of the recorder's clock.
  ///
  /// A `ZfaVirtualClock` reports its own [ZfaVirtualClock.epoch], so a replay
  /// reconstructs the identical time base; any other clock reports the oldest
  /// surviving record's instant (its current instant when the ring is empty),
  /// so a real bundle replays monotonic with its recorded span.
  final DateTime clockEpoch;

  /// The connectivity state in effect at export, as its
  /// [ZfaConnectivityState.name].
  ///
  /// Stored as the name rather than the enum so an artifact written by a newer
  /// app carrying a state this kernel does not know still decodes at the
  /// boundary; [ZfaIncidentBundleConnectivity.connectivityState] resolves it
  /// back to the enum.
  final String connectivity;

  /// The market context in effect at export, when one was captured.
  final ZfaMarketContext? marketContext;

  /// Store revision hashes observed before export, keyed by store name.
  final Map<String, String> storeRevisions;

  /// The failure that triggered the export, when the export was failure
  /// driven (an uncaught crash or a "Report Problem" tap).
  final AppFailure? failure;

  /// Entries the recorder's ring buffer evicted before export.
  ///
  /// A non-zero count is honest about a truncated trace: the timeline is
  /// complete from the oldest surviving record, not from boot.
  final int droppedRecords;

  /// The timeline, oldest first.
  final List<ZfaFlightRecord> records;

  const $ZfaIncidentBundle({
    required this.schemaVersion,
    required this.createdAt,
    required this.appVersion,
    this.bootId,
    required this.clockEpoch,
    required this.connectivity,
    this.marketContext,
    required this.storeRevisions,
    this.failure,
    required this.droppedRecords,
    required this.records,
  });
}

/// The typed view of a bundle's recorded connectivity.
extension ZfaIncidentBundleConnectivity on ZfaIncidentBundle {
  /// The connectivity state recorded at export.
  ///
  /// A name this kernel does not know (a bundle from a newer app) reads as
  /// [ZfaConnectivityState.offline]: the safe answer for background work is to
  /// assume no link rather than to flush through one that may not exist.
  ZfaConnectivityState get connectivityState {
    for (final state in ZfaConnectivityState.values) {
      if (state.name == connectivity) return state;
    }
    return ZfaConnectivityState.offline;
  }
}

/// The canonical-JSON export of an incident bundle.
extension ZfaIncidentBundleTraceJson on ZfaIncidentBundle {
  /// The `.zfa.trace.json` artifact: this bundle as canonical JSON.
  ///
  /// Canonical means object keys are sorted by their encoded key, so two
  /// bundles that differ only in map insertion order serialize byte for byte
  /// identically, and a re-export of a replayed bundle is diffable against the
  /// original. Round-trips through [zfaIncidentBundleFromTraceJson].
  String toTraceJson() => zfaCanonicalJson(toWire());
}

/// Decodes a `.zfa.trace.json` artifact back into a bundle.
///
/// Throws a [FormatException] when [source] is not JSON, when its root is not
/// a JSON object, when the object fails the generated boundary validation
/// (a missing or mistyped field), or when its `schemaVersion` is not
/// [zfaIncidentBundleSchemaVersion] — a version this reader does not
/// understand is refused, never guessed at. A field the schema does not know
/// is tolerated, as the generated tolerant wire mode is: an older reader can
/// still replay a bundle written by a newer recorder that only added fields.
ZfaIncidentBundle zfaIncidentBundleFromTraceJson(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException catch (error) {
    throw FormatException(
      'Not a .zfa.trace.json artifact: ${error.message}',
      source,
      error.offset,
    );
  }
  if (decoded is! Map<String, Object?>) {
    throw FormatException(
      'Not a .zfa.trace.json artifact: the root must be a JSON object, was '
      '${decoded.runtimeType}',
      source,
    );
  }
  return ZfaIncidentBundle.fromWire(decoded).fold(
    (bundle) => bundle.schemaVersion == zfaIncidentBundleSchemaVersion
        ? bundle
        : throw FormatException(
            'Not a .zfa.trace.json artifact: unsupported schemaVersion '
            '${bundle.schemaVersion}',
            source,
          ),
    (error) => throw FormatException(
      'Not a .zfa.trace.json artifact: ${error.targetType} failed boundary '
      'validation with ${error.violations.length} violation(s)',
      source,
    ),
  );
}
