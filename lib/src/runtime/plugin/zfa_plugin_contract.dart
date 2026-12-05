import 'package:meta/meta.dart';

/// The versioned contract an external Zuraffa plugin implements (ZFC-019).
///
/// Layer 1 owns this seam so plugin authors target a **stable, versioned**
/// contract instead of the generator's internals: `zuraffa_codegen` loads a
/// plugin listed in `zfa.yaml` over **stdio JSON-RPC**, and every message the
/// plugin exchanges carries the [GeneratedFileSpec] JSON protocol described by
/// this descriptor.
///
/// The contract is pinned by [pluginApiVersion]. A plugin whose wire form
/// advertises a different version is refused at the boundary ([fromWire]
/// answers `null`) rather than loaded against an incompatible protocol, so a
/// breaking change to the seam is a deliberate version bump — never a silent
/// drift.
///
/// The type is `final` and `@immutable` (AGENTS.md rule 3): the descriptor is
/// a compile-time constant (`const ZfaPluginContract()`), and its wire form is
/// fully determined by the pinned fields below.
@immutable
final class ZfaPluginContract {
  /// The single source of truth for the plugin ABI version.
  ///
  /// Pinned to `1`: the first versioned external-plugin seam. Bump this — and
  /// only this — when the [GeneratedFileSpec] protocol changes incompatibly.
  static const int pluginApiVersion = 1;

  /// The wire protocol the contract speaks.
  static const String _protocol = 'json-rpc';

  /// The transport the codegen host uses to reach the plugin.
  static const String _transport = 'stdio';

  /// The plugin manifest the codegen host reads a plugin's declaration from.
  static const String _configKey = 'zfa.yaml';

  /// The name of the JSON protocol schema a plugin's emitted files conform to.
  static const String _generatedFileSpecType = 'GeneratedFileSpec';

  /// The capabilities every conforming plugin advertises.
  static const List<String> _capabilities = <String>['json-rpc', 'stdio'];

  /// A version-pinned plugin contract descriptor.
  const ZfaPluginContract();

  /// The wire protocol the contract speaks (`json-rpc`).
  String get protocol => _protocol;

  /// The transport the codegen host uses to reach the plugin (`stdio`).
  String get transport => _transport;

  /// The plugin manifest the codegen host reads (`zfa.yaml`).
  String get configKey => _configKey;

  /// The JSON protocol schema a plugin's emitted files conform to.
  String get generatedFileSpecType => _generatedFileSpecType;

  /// The capabilities every conforming plugin advertises.
  List<String> get capabilities => List<String>.unmodifiable(_capabilities);

  /// Renders this contract as its JSON wire form.
  Map<String, Object?> toWire() => <String, Object?>{
    'pluginApiVersion': pluginApiVersion,
    'protocol': _protocol,
    'transport': _transport,
    'configKey': _configKey,
    'generatedFileSpecType': _generatedFileSpecType,
    'capabilities': <String>[..._capabilities],
  };

  /// Decodes a contract from its JSON [raw] wire form.
  ///
  /// Returns the canonical [ZfaPluginContract] when [raw] is a map whose
  /// `pluginApiVersion` equals [pluginApiVersion], and `null` for any other
  /// input — a non-map payload or a mismatched version — so an incompatible
  /// plugin is refused at the boundary rather than loaded against a protocol
  /// it does not implement.
  static ZfaPluginContract? fromWire(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    return raw['pluginApiVersion'] == pluginApiVersion
        ? const ZfaPluginContract()
        : null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ZfaPluginContract;

  @override
  int get hashCode => pluginApiVersion;

  @override
  String toString() =>
      'ZfaPluginContract(pluginApiVersion: $pluginApiVersion, '
      'protocol: $_protocol, transport: $_transport, '
      'configKey: $_configKey, '
      'generatedFileSpecType: $_generatedFileSpecType)';
}
