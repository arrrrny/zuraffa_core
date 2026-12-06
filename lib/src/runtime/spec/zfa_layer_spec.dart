/// The Layer 3 self-host descriptor vocabulary (ZFC-020).
///
/// A [ZfaLayerSpec] is the single descriptor a Layer 2 self-host factory reads
/// to emit a host: which persistence backend, which capability services, which
/// replica link, and how the DI bootstrap, testing contract and Flutter bridge
/// are wired. The variant sub-descriptors are enums (value semantics, exhaustive
/// `switch`); the structural sub-descriptors are `@immutable` value objects.
///
/// The one exception is [ZfaPersistenceDescriptor]: it carries per-target
/// metadata (a Hive box name, SQLite table names, a WAL directory), which a
/// bare enum cannot express, so it is a sealed Zorphy union (zuraffa_core#76,
/// row 6) — its four leaves are generated `@ZorphyValue` archetypes with value
/// equality and a wire codec.
///
/// The rest of the vocabulary is hand-written and consumed at codegen time as
/// immutable Dart values — no other descriptor serializes across a wire yet, so
/// none carries a generated `ZorphyValue` codec. A codec is added when a
/// factory first serializes one.
library;

import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_layer_spec.zorphy.dart';

/// A typed diagnostic a generated Layer 3 host throws when its own contract is
/// misused (ZFC-020).
///
/// The DI/bootstrap factory (`zuraffa_codegen` #106) emits composition roots
/// that signal misuse — resolving a service before bootstrap, registering a
/// duplicate type, driving a torn-down host — through this type rather than a
/// raw exception (AGENTS.md rule 4). [fixHint] is the actionable remediation a
/// developer reads to correct the call; it is carried beside [message] so the
/// diagnostic is self-explaining at the throw site.
///
/// It is an [Exception] so an emitted host can `throw` it without tripping the
/// `only_throw_errors` lint, and a value object (value equality over both
/// fields) so two identical misuses compare equal in a test.
@immutable
final class ZfaMisuseError implements Exception {
  /// A human-readable description of the misuse.
  final String message;

  /// The remediation that corrects the misuse.
  final String fixHint;

  /// A typed misuse diagnostic carrying [message] and its [fixHint].
  const ZfaMisuseError(this.message, {required this.fixHint});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaMisuseError &&
          other.message == message &&
          other.fixHint == fixHint;

  @override
  int get hashCode => Object.hash(message, fixHint);

  @override
  String toString() => 'ZfaMisuseError(message: $message, fixHint: $fixHint)';
}

/// The persistence backend a self-host spec selects (ZFC-020; zuraffa_core#76,
/// row 6).
///
/// A sealed Zorphy union rather than an enum because each target carries
/// per-target metadata a bare enum value cannot: a Hive box name, the SQLite
/// table names, or the write-ahead log's directory and schema version.
///
/// [ZfaPersistenceDescriptor] is `sealed`, so a `switch` over it is exhaustive
/// with no default arm. The leaves are built through the generated redirecting
/// factories (`ZfaPersistenceDescriptor.inMemory()`,
/// `ZfaPersistenceDescriptor.sqlite()`, …) and every leaf has value equality
/// and a wire codec.
@ZorphyUnion()
@immutable
abstract class $ZfaPersistenceDescriptor {
  /// Ephemeral, process-local storage.
  const factory $ZfaPersistenceDescriptor.inMemory() =
      $InMemoryPersistenceDescriptor;

  /// `hive_ce` boxed storage under [boxName].
  const factory $ZfaPersistenceDescriptor.hiveCe({required String boxName}) =
      $HiveCePersistenceDescriptor;

  /// A SQLite database, with the kernel's default table names unless overridden.
<<<<<<<< HEAD:lib/src/runtime/layer/zfa_layer_spec.dart
  const factory $ZfaPersistenceDescriptor.sqlite({
    String tasksTable,
    String checkpointsTable,
    String idempotencyTable,
    String journalTable,
    String outboxTable,
  }) = $SqlitePersistenceDescriptor;

  /// An append-only file-backed write-ahead log under [directoryPath].
  ///
  /// [schemaVersion] defaults to `1` on the leaf; the factory declares it
  /// default-less because Dart forbids a default on a redirecting factory,
  /// and the generated factory carries the leaf's default (zorphy#607).
  const factory $ZfaPersistenceDescriptor.fileWal({
    required String directoryPath,
    int schemaVersion,
  }) = $FileWalPersistenceDescriptor;
========
  ///
  /// A body factory rather than a redirect: Dart forbids a default on a
  /// redirecting factory, and a default-less redirect to the leaf's
  /// all-required `fromTrusted` does not compile once generated (the zorphy
  /// 3.0.3 emitter only routes DECLARED defaults to a body factory). The leaf
  /// constructors carry the kernel defaults; the factory forwards verbatim.
  factory $ZfaPersistenceDescriptor.sqlite({
    String tasksTable = 'zfa_tasks',
    String checkpointsTable = 'zfa_task_checkpoints',
    String idempotencyTable = 'zfa_idempotency',
    String journalTable = 'zfa_wal_journal',
    String outboxTable = 'zfa_sync_outbox',
  }) => $SqlitePersistenceDescriptor(
    tasksTable: tasksTable,
    checkpointsTable: checkpointsTable,
    idempotencyTable: idempotencyTable,
    journalTable: journalTable,
    outboxTable: outboxTable,
  );

  /// An append-only file-backed write-ahead log under [directoryPath].
  ///
  /// [schemaVersion] defaults to `1`. A body factory for the same reason as
  /// [ZfaPersistenceDescriptor.sqlite].
  factory $ZfaPersistenceDescriptor.fileWal({
    required String directoryPath,
    int schemaVersion = 1,
  }) => $FileWalPersistenceDescriptor(
    directoryPath: directoryPath,
    schemaVersion: schemaVersion,
  );
>>>>>>>> origin/feat/issue-79:lib/src/runtime/spec/zfa_layer_spec.dart
}

/// The [ZfaPersistenceDescriptor] leaf for ephemeral, process-local storage.
@ZorphyValue()
@immutable
class $InMemoryPersistenceDescriptor implements $ZfaPersistenceDescriptor {
  const $InMemoryPersistenceDescriptor();
}

/// The [ZfaPersistenceDescriptor] leaf for `hive_ce` boxed storage.
@ZorphyValue()
@immutable
class $HiveCePersistenceDescriptor implements $ZfaPersistenceDescriptor {
  /// The `hive_ce` box the host persists into.
  final String boxName;

  const $HiveCePersistenceDescriptor({required this.boxName});
}

/// The [ZfaPersistenceDescriptor] leaf for a SQLite database.
@ZorphyValue()
@immutable
class $SqlitePersistenceDescriptor implements $ZfaPersistenceDescriptor {
  /// The durable-task table.
  final String tasksTable;

  /// The task-checkpoint table.
  final String checkpointsTable;

  /// The exactly-once idempotency table.
  final String idempotencyTable;

  /// The write-ahead journal table.
  final String journalTable;

  /// The sync outbox table.
  final String outboxTable;

  const $SqlitePersistenceDescriptor({
    this.tasksTable = 'zfa_tasks',
    this.checkpointsTable = 'zfa_task_checkpoints',
    this.idempotencyTable = 'zfa_idempotency',
    this.journalTable = 'zfa_wal_journal',
    this.outboxTable = 'zfa_sync_outbox',
  });
}

/// The [ZfaPersistenceDescriptor] leaf for an append-only file-backed WAL.
@ZorphyValue()
@immutable
class $FileWalPersistenceDescriptor implements $ZfaPersistenceDescriptor {
  /// The directory the append-only log segments live in.
  final String directoryPath;

  /// The on-disk record schema version, bumped on an incompatible change.
  final int schemaVersion;

  const $FileWalPersistenceDescriptor({
    required this.directoryPath,
    this.schemaVersion = 1,
  });
}

/// A capability service a self-host spec exposes (ZFC-020).
enum ZfaCapabilityDescriptor {
  /// Time and sleep (see `ClockService`).
  clock,

  /// Unique id generation (see `RandomIdService`).
  randomId,

  /// Content hashing (see `CryptoHashService`).
  cryptoHash,

  /// Localization (see `I18nService`).
  i18n,

  /// Session storage (see `SessionService`).
  session,
}

/// The transport a self-host spec links replicas with (ZFC-020).
enum ZfaLinkDescriptor {
  /// Same-isolate loopback.
  inProcess,

  /// A pair of isolate ports.
  isolate,

  /// A cross-process socket.
  socket,
}

/// The DI bootstrap a self-host spec generates (ZFC-020).
///
/// [entrypoint] is the function the generated composition root calls to build
/// the container; [eagerSingletons] controls whether singletons are built up
/// front or on first resolve.
@immutable
final class ZfaDiBootstrapDescriptor {
  /// The composition-root entrypoint function name.
  final String entrypoint;

  /// Whether singletons are constructed eagerly at bootstrap.
  final bool eagerSingletons;

  /// A DI bootstrap descriptor.
  const ZfaDiBootstrapDescriptor({
    required this.entrypoint,
    this.eagerSingletons = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaDiBootstrapDescriptor &&
          other.entrypoint == entrypoint &&
          other.eagerSingletons == eagerSingletons;

  @override
  int get hashCode => Object.hash(entrypoint, eagerSingletons);

  @override
  String toString() =>
      'ZfaDiBootstrapDescriptor(entrypoint: $entrypoint, '
      'eagerSingletons: $eagerSingletons)';
}

/// The testing contract a self-host spec generates (ZFC-020).
///
/// [injectFakes] swaps real providers for in-memory fakes under test;
/// [deterministicClock] pins the clock to a controllable source so time-based
/// flows are reproducible.
@immutable
final class ZfaTestingContract {
  /// Whether providers are replaced with fakes under test.
  final bool injectFakes;

  /// Whether the clock is pinned to a deterministic source.
  final bool deterministicClock;

  /// A testing contract.
  const ZfaTestingContract({
    this.injectFakes = true,
    this.deterministicClock = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaTestingContract &&
          other.injectFakes == injectFakes &&
          other.deterministicClock == deterministicClock;

  @override
  int get hashCode => Object.hash(injectFakes, deterministicClock);

  @override
  String toString() =>
      'ZfaTestingContract(injectFakes: $injectFakes, '
      'deterministicClock: $deterministicClock)';
}

/// The Flutter widget bridge a self-host spec generates (ZFC-020).
///
/// [mountPoint] is the widget the generated app mounts the host under;
/// [hotReload] enables hot reload for the bridge in development builds.
@immutable
final class ZfaWidgetBridgeDescriptor {
  /// The widget the host mounts under.
  final String mountPoint;

  /// Whether hot reload is enabled for the bridge.
  final bool hotReload;

  /// A Flutter widget bridge descriptor.
  const ZfaWidgetBridgeDescriptor({
    required this.mountPoint,
    this.hotReload = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaWidgetBridgeDescriptor &&
          other.mountPoint == mountPoint &&
          other.hotReload == hotReload;

  @override
  int get hashCode => Object.hash(mountPoint, hotReload);

  @override
  String toString() =>
      'ZfaWidgetBridgeDescriptor(mountPoint: $mountPoint, '
      'hotReload: $hotReload)';
}

/// The complete Layer 3 self-host spec a Layer 2 factory consumes (ZFC-020).
///
/// Bundles the public export names with every sub-descriptor a factory needs to
/// emit a host. Value equality compares [publicExports] structurally, so two
/// specs with the same exports and sub-descriptors are equal.
@immutable
final class ZfaLayerSpec {
  /// The public export names the generated host re-exports.
  final List<String> publicExports;

  /// The persistence backend.
  final ZfaPersistenceDescriptor persistence;

  /// The capability services exposed.
  final ZfaCapabilityDescriptor capabilities;

  /// The replica link transport.
  final ZfaLinkDescriptor links;

  /// The DI bootstrap descriptor.
  final ZfaDiBootstrapDescriptor diContract;

  /// The testing contract.
  final ZfaTestingContract testingContract;

  /// The Flutter widget bridge descriptor.
  final ZfaWidgetBridgeDescriptor flutterBridge;

  /// A Layer 3 self-host spec.
  const ZfaLayerSpec({
    required this.publicExports,
    required this.persistence,
    required this.capabilities,
    required this.links,
    required this.diContract,
    required this.testingContract,
    required this.flutterBridge,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZfaLayerSpec &&
          _listEquals(other.publicExports, publicExports) &&
          other.persistence == persistence &&
          other.capabilities == capabilities &&
          other.links == links &&
          other.diContract == diContract &&
          other.testingContract == testingContract &&
          other.flutterBridge == flutterBridge;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(publicExports),
    persistence,
    capabilities,
    links,
    diContract,
    testingContract,
    flutterBridge,
  );

  @override
  String toString() =>
      'ZfaLayerSpec(publicExports: $publicExports, '
      'persistence: $persistence, capabilities: $capabilities, '
      'links: $links, diContract: $diContract, '
      'testingContract: $testingContract, flutterBridge: $flutterBridge)';

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
