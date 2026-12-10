/// The Layer 3 self-host descriptor vocabulary (ZFC-020).
///
/// A [ZfaLayerSpec] is the single descriptor a Layer 2 self-host factory reads
/// to emit a host: which persistence backend, which capability services, which
/// replica link, and how the DI bootstrap, testing contract and Flutter bridge
/// are wired. The variant sub-descriptors are enums (value semantics, exhaustive
/// `switch`); the structural sub-descriptors are Zorphy value archetypes.
///
/// Three of them are sealed Zorphy unions rather than enums or plain
/// archetypes, because a bare enum cannot carry what each one has to: the
/// per-target metadata of [ZfaPersistenceDescriptor] (a Hive box name, SQLite
/// table names, a WAL directory; zuraffa_core#76, row 6), and — now that the
/// bootstrap carries policies instead of `bool` flags (ZFC-D1, #154) —
/// [ZfaSingletonPolicy] (`eager` / `lazy`) and [ZfaRecoveryPolicy]
/// (`recoverOnStartup` / `deferRecovery`). Their leaves are generated
/// `@ZorphyValue` archetypes with value equality and a wire codec.
/// [ZfaTaskRecoveryOutcome] is the one plain archetype this file adds beside
/// them: the typed per-task row a generated bootstrap reports recovery into.
///
/// The structural descriptors are archetypes, not hand-written value objects:
/// a class whose entire content is fields with equality, `hashCode` and
/// `toString` written by hand is generator work wearing a human's handwriting.
/// `ZorphyValue` owns that surface (equality, `copyWith`, lenses, the wire codec
/// and the mock seeder), so it is generated — and the generated part is covered
/// by an emitted contract suite instead of by mutation scope. Only the
/// vocabulary that is not plain data stays hand-written: the enums (exhaustive
/// `switch`) and [`ZfaMisuseError`], which is a throwable the emitters throw.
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

  /// Idempotency ownership (see `IdempotencyOwnerService`).
  idempotencyOwner,

  /// Scheduling (see `SchedulerService`).
  scheduler,

  /// Key/value storage (see `KeyValueStore`).
  keyValueStore,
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

/// How the generated composition root constructs its singletons (ZFC-D1, #154).
///
/// A sealed Zorphy union rather than a `bool eagerSingletons` flag: the
/// composition root is the most important service in a generated host, and a
/// behavioural `bool` on it is what `zuraffa_codegen`'s ZFA007 forbids on every
/// other service. A `switch` over this union is exhaustive with no default arm,
/// so a third policy cannot be added without every consumer revisiting its
/// decision.
///
/// - [EagerSingletonPolicy] — every singleton is built during bootstrap.
/// - [LazySingletonPolicy] — a singleton is built on its first resolve.
@ZorphyUnion()
@immutable
abstract class $ZfaSingletonPolicy {
  /// Builds every singleton up front, during bootstrap.
  factory $ZfaSingletonPolicy.eager() = $EagerSingletonPolicy;

  /// Builds a singleton on its first resolve.
  factory $ZfaSingletonPolicy.lazy() = $LazySingletonPolicy;
}

/// The `eager` policy: singletons are constructed during bootstrap (#154).
@ZorphyValue()
@immutable
class $EagerSingletonPolicy implements $ZfaSingletonPolicy {
  const $EagerSingletonPolicy();
}

/// The `lazy` policy: singletons are constructed on first resolve (#154).
@ZorphyValue()
@immutable
class $LazySingletonPolicy implements $ZfaSingletonPolicy {
  const $LazySingletonPolicy();
}

/// When the generated composition root replays the pending WAL recovery set
/// (ZFC-D1, #154).
///
/// The `bool recoverOnStartup` counterpart, for the same reason as
/// [ZfaSingletonPolicy]: which moment recovery runs is a policy, and the
/// generated bootstrap carries it as one.
///
/// - [RecoverOnStartupPolicy] — recovery runs inside `run()`, before the host
///   is handed back to the caller.
/// - [DeferRecoveryPolicy] — `run()` returns immediately; the caller drives
///   `ZfaSupervisor.recover` when its own readiness gate allows it.
@ZorphyUnion()
@immutable
abstract class $ZfaRecoveryPolicy {
  /// Replays the pending WAL records during bootstrap.
  factory $ZfaRecoveryPolicy.recoverOnStartup() = $RecoverOnStartupPolicy;

  /// Leaves recovery to the caller after bootstrap returns.
  factory $ZfaRecoveryPolicy.deferRecovery() = $DeferRecoveryPolicy;
}

/// The `recoverOnStartup` policy: recovery runs inside bootstrap (#154).
@ZorphyValue()
@immutable
class $RecoverOnStartupPolicy implements $ZfaRecoveryPolicy {
  const $RecoverOnStartupPolicy();
}

/// The `deferRecovery` policy: the caller drives recovery (#154).
@ZorphyValue()
@immutable
class $DeferRecoveryPolicy implements $ZfaRecoveryPolicy {
  const $DeferRecoveryPolicy();
}

/// One task's recovery result, as the generated bootstrap reports it (#154).
///
/// The emitted `run` used to publish recovery through an untyped
/// `Map<String, Result<Object?, AppFailure>>`, which a UI cannot project onto a
/// row. This archetype is the typed row instead: which task, how long it took,
/// and — when it failed — the failure's wire form.
///
/// The failure is carried as [failureWire] rather than a `Result` because a
/// `Result` is a sealed hand-written union, not an archetype: the generated
/// layer folds the wire bytes back into the typed failure it already imports,
/// and the kernel keeps no report aggregation of its own. A `null`
/// [failureWire] is the `ok` case.
@ZorphyValue()
@immutable
class $ZfaTaskRecoveryOutcome {
  /// The task's stable id (`<name>@<version>#<inputHash>`).
  final String taskId;

  /// The task's registered name.
  final String taskName;

  /// How long the recovery run took.
  final int durationMillis;

  /// The failure's wire form, or `null` when the task recovered.
  final Map<String, Object?>? failureWire;

  /// A recovery outcome for one task.
  const $ZfaTaskRecoveryOutcome({
    required this.taskId,
    required this.taskName,
    required this.durationMillis,
    this.failureWire,
  });
}

/// The DI bootstrap a self-host spec generates (ZFC-020).
///
/// [entrypoint] is the function the generated composition root calls to build
/// the container; [singletonPolicy] and [recoveryPolicy] are the two
/// behavioural decisions it takes — as policies, never as `bool` flags
/// (ZFC-D1, #154).
@ZorphyValue()
@immutable
class $ZfaDiBootstrapDescriptor {
  /// The composition-root entrypoint function name.
  final String entrypoint;

  /// Whether singletons are built up front or on first resolve.
  final ZfaSingletonPolicy singletonPolicy;

  /// Whether recovery runs during bootstrap or is left to the caller.
  final ZfaRecoveryPolicy recoveryPolicy;

  /// A DI bootstrap descriptor.
  const $ZfaDiBootstrapDescriptor({
    required this.entrypoint,
    required this.singletonPolicy,
    required this.recoveryPolicy,
  });
}

/// The testing contract a self-host spec generates (ZFC-020).
///
/// [injectFakes] swaps real providers for in-memory fakes under test;
/// [deterministicClock] pins the clock to a controllable source so time-based
/// flows are reproducible.
@ZorphyValue()
@immutable
class $ZfaTestingContract {
  /// Whether providers are replaced with fakes under test.
  final bool injectFakes;

  /// Whether the clock is pinned to a deterministic source.
  final bool deterministicClock;

  /// A testing contract.
  const $ZfaTestingContract({
    this.injectFakes = true,
    this.deterministicClock = true,
  });
}

/// The Flutter widget bridge a self-host spec generates (ZFC-020).
///
/// [mountPoint] is the widget the generated app mounts the host under;
/// [hotReload] enables hot reload for the bridge in development builds.
@ZorphyValue()
@immutable
class $ZfaWidgetBridgeDescriptor {
  /// The widget the host mounts under.
  final String mountPoint;

  /// Whether hot reload is enabled for the bridge.
  final bool hotReload;

  /// A Flutter widget bridge descriptor.
  const $ZfaWidgetBridgeDescriptor({
    required this.mountPoint,
    this.hotReload = true,
  });
}

/// The complete Layer 3 self-host spec a Layer 2 factory consumes (ZFC-020).
///
/// Bundles the public export names with every sub-descriptor a factory needs to
/// emit a host. Value equality compares [publicExports] structurally, so two
/// specs with the same exports and sub-descriptors are equal.
@ZorphyValue()
@immutable
class $ZfaLayerSpec {
  /// The public export names the generated host re-exports.
  final List<String> publicExports;

  /// The persistence backend.
  final ZfaPersistenceDescriptor persistence;

  /// The capability services exposed, as a canonical list.
  ///
  /// Canonical form is [ZfaCapabilityDescriptor] declaration order with no
  /// duplicates; compare two specs' capabilities as sets with `.toSet()`.
  /// The field is a `List` and not a `Set` because zorphy's boundary emitter
  /// has no `Set` wire bucket: a `Set<T>` field falls through to the scalar
  /// is-test bucket, so it can neither be JSON-encoded nor decoded. A list is
  /// the canonical collection the wire carries (zuraffa_core#196).
  final List<ZfaCapabilityDescriptor> capabilities;

  /// The replica link transport.
  final ZfaLinkDescriptor links;

  /// The DI bootstrap descriptor.
  final ZfaDiBootstrapDescriptor diContract;

  /// The testing contract.
  final ZfaTestingContract testingContract;

  /// The Flutter widget bridge descriptor.
  final ZfaWidgetBridgeDescriptor flutterBridge;

  /// A Layer 3 self-host spec.
  const $ZfaLayerSpec.fromTrusted({
    required this.publicExports,
    required this.persistence,
    required this.capabilities,
    required this.links,
    required this.diContract,
    required this.testingContract,
    required this.flutterBridge,
  });
}
