/// The Layer 3 self-host descriptor vocabulary (ZFC-020).
///
/// A [ZfaLayerSpec] is the single descriptor a Layer 2 self-host factory reads
/// to emit a host: which persistence backend, which capability services, which
/// replica link, and how the DI bootstrap, testing contract and Flutter bridge
/// are wired. The variant sub-descriptors are enums (value semantics, exhaustive
/// `switch`); the structural sub-descriptors are `@immutable` value objects.
///
/// The vocabulary is hand-written and consumed at codegen time as immutable
/// Dart values — no descriptor serializes across a wire yet, so none carries a
/// generated `ZorphyValue` codec. A codec is added when a factory first
/// serializes one.
library;

import 'package:meta/meta.dart';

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

/// The persistence backend a self-host spec selects (ZFC-020).
enum ZfaPersistenceDescriptor {
  /// Ephemeral, process-local storage.
  inMemory,

  /// `hive_ce` boxed storage.
  hiveCe,

  /// A SQLite database.
  sqlite,

  /// Append-only file-backed write-ahead log.
  fileWal,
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
