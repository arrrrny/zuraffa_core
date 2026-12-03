/// The Layer 3 self-host descriptor vocabulary (ZFC-020 / arrrrny/zuraffa_core#66).
///
/// A [ZfaLayerSpec] is the compile-time description of everything the Layer 2
/// self-host emitters (`zuraffa_codegen`, ZCG-011) generate into Layer 3
/// (`package:zuraffa` / `package:zuraffa_flutter`). It is a pure value object:
/// the emitters are a deterministic function of a [ZfaLayerSpec] to the emitted
/// file set, so the spec carries no behavior — only the axis selections below.
///
/// Every type is `@immutable` and `final` (AGENTS.md rule 3). The axis kinds are
/// closed [enum]s; the descriptors wrap a kind (or, for the marker descriptors,
/// nothing) and compare by value so a spec is usable as a determinism key.
library;

import 'package:meta/meta.dart';

/// The persistence axis a [ZfaPersistenceDescriptor] selects (ZCG-011 / #104).
enum ZfaPersistenceKind {
  /// Reactive in-memory store.
  inMemory,

  /// `hive_ce` box store.
  hiveCe,

  /// `sqlite3` table store.
  sqlite,

  /// Append-only file write-ahead log store.
  fileWal,
}

/// The capability axis a [ZfaCapabilityDescriptor] selects (ZCG-011 / #110).
enum ZfaCapabilityKind {
  /// Wall-clock / virtual clock.
  clock,

  /// UUID / seeded random id.
  randomId,

  /// SHA-256 content hash.
  cryptoHash,

  /// Localization lookup.
  i18n,

  /// Session token store.
  session,
}

/// The transport axis a [ZfaLinkDescriptor] selects (ZCG-011 / #105).
enum ZfaLinkKind {
  /// In-process direct call.
  inProcess,

  /// Isolate message passing.
  isolate,

  /// Socket stream.
  socket,
}

/// The persistence sub-descriptor of a [ZfaLayerSpec] (ZCG-011 / #104).
@immutable
final class ZfaPersistenceDescriptor {
  /// Selects the persistence [kind].
  const ZfaPersistenceDescriptor(this.kind);

  /// The selected persistence mechanism.
  final ZfaPersistenceKind kind;

  @override
  bool operator ==(Object other) =>
      other is ZfaPersistenceDescriptor && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'ZfaPersistenceDescriptor(${kind.name})';
}

/// The capability sub-descriptor of a [ZfaLayerSpec] (ZCG-011 / #110).
@immutable
final class ZfaCapabilityDescriptor {
  /// Selects the capability [kind].
  const ZfaCapabilityDescriptor(this.kind);

  /// The selected capability.
  final ZfaCapabilityKind kind;

  @override
  bool operator ==(Object other) =>
      other is ZfaCapabilityDescriptor && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'ZfaCapabilityDescriptor(${kind.name})';
}

/// The transport sub-descriptor of a [ZfaLayerSpec] (ZCG-011 / #105).
@immutable
final class ZfaLinkDescriptor {
  /// Selects the transport [kind].
  const ZfaLinkDescriptor(this.kind);

  /// The selected transport.
  final ZfaLinkKind kind;

  @override
  bool operator ==(Object other) =>
      other is ZfaLinkDescriptor && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'ZfaLinkDescriptor(${kind.name})';
}

/// The DI & bootstrap sub-descriptor of a [ZfaLayerSpec] (ZCG-011 / #106).
///
/// A marker: Layer 3 always emits the typed container, the `get_it` adapter and
/// the bootstrap, so the descriptor carries no options.
@immutable
final class ZfaDiBootstrapDescriptor {
  /// A DI & bootstrap descriptor.
  const ZfaDiBootstrapDescriptor();

  @override
  bool operator ==(Object other) => other is ZfaDiBootstrapDescriptor;

  @override
  int get hashCode => 0xD1B0;

  @override
  String toString() => 'ZfaDiBootstrapDescriptor()';
}

/// The testing sub-descriptor of a [ZfaLayerSpec] (ZCG-011 / #107).
///
/// A marker: Layer 3 always emits the proof harness, the world-differential gate
/// and the fault injectors, so the descriptor carries no options.
@immutable
final class ZfaTestingContract {
  /// A testing contract descriptor.
  const ZfaTestingContract();

  @override
  bool operator ==(Object other) => other is ZfaTestingContract;

  @override
  int get hashCode => 0x7EA5;

  @override
  String toString() => 'ZfaTestingContract()';
}

/// One Flutter-bridge widget a [ZfaLayerSpec] exposes (ZCG-011 / #45).
@immutable
final class ZfaWidgetBridgeDescriptor {
  /// Exposes the bridge widget named [widgetClass] (PascalCase).
  const ZfaWidgetBridgeDescriptor(this.widgetClass);

  /// The bridge widget class name, e.g. `CleanView`.
  final String widgetClass;

  @override
  bool operator ==(Object other) =>
      other is ZfaWidgetBridgeDescriptor && other.widgetClass == widgetClass;

  @override
  int get hashCode => widgetClass.hashCode;

  @override
  String toString() => 'ZfaWidgetBridgeDescriptor($widgetClass)';
}

/// The complete Layer 3 self-host specification (ZFC-020 / arrrrny/zuraffa_core#66).
///
/// The self-host emitters are a pure, deterministic function of a [ZfaLayerSpec]
/// to the emitted Layer 3 file set. The spec is a value object: two specs with
/// equal fields are equal, which is what the byte-determinism gate pins.
@immutable
final class ZfaLayerSpec {
  /// Describes the Layer 3 package to emit.
  const ZfaLayerSpec({
    required this.publicExports,
    required this.persistence,
    required this.capabilities,
    required this.links,
    required this.diBootstrap,
    required this.testing,
    required this.widgets,
  });

  /// The sorted core public-surface symbols Layer 3 re-exports.
  final List<String> publicExports;

  /// The persistence axis selection.
  final ZfaPersistenceDescriptor persistence;

  /// The capability axis selections.
  final List<ZfaCapabilityDescriptor> capabilities;

  /// The transport axis selection.
  final ZfaLinkDescriptor links;

  /// The DI & bootstrap selection.
  final ZfaDiBootstrapDescriptor diBootstrap;

  /// The testing contract selection.
  final ZfaTestingContract testing;

  /// The Flutter-bridge widgets Layer 3 exposes.
  final List<ZfaWidgetBridgeDescriptor> widgets;

  @override
  bool operator ==(Object other) =>
      other is ZfaLayerSpec &&
      _listEquals(other.publicExports, publicExports) &&
      other.persistence == persistence &&
      _listEquals(other.capabilities, capabilities) &&
      other.links == links &&
      other.diBootstrap == diBootstrap &&
      other.testing == testing &&
      _listEquals(other.widgets, widgets);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(publicExports),
    persistence,
    Object.hashAll(capabilities),
    links,
    diBootstrap,
    testing,
    Object.hashAll(widgets),
  );

  @override
  String toString() =>
      'ZfaLayerSpec('
      '${publicExports.length} exports, '
      'persistence: ${persistence.kind.name}, '
      '${capabilities.length} capabilities, '
      'links: ${links.kind.name}, '
      '${widgets.length} widgets)';
}

/// Whether two lists are element-wise equal.
bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
