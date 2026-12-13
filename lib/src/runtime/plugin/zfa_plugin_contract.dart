import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_plugin_contract.zorphy.dart';

/// The single source of truth for the plugin ABI version.
///
/// Pinned to `1`: the first versioned external-plugin seam. Bump this — and
/// only this — when the [GeneratedFileSpec] protocol changes incompatibly.
///
/// The plugin seam is stable and versioned on purpose (ZFC-019): Layer 1 owns
/// it so plugin authors target this contract instead of the generator's
/// internals. `zuraffa_codegen` loads a plugin listed in `zfa.yaml` over
/// **stdio JSON-RPC**, and every message the plugin exchanges carries the
/// [GeneratedFileSpec] JSON protocol described here.
const int kZfaPluginApiVersion = 1;

/// A version-pinned plugin contract descriptor (ZFC-019).
///
/// The contract is pinned by [kZfaPluginApiVersion]. A plugin whose wire form
/// advertises a different version is refused at the boundary
/// ([tryDecodePluginContract] answers `null`) rather than loaded against an
/// incompatible protocol, so a breaking change to the seam is a deliberate
/// version bump — never a silent drift.
///
/// Every field carries the pinned default, so `const ZfaPluginContract()`
/// stays available in a const context while a decoded contract is validated
/// by the generated boundary codec.
@ZorphyValue()
final class $ZfaPluginContract {
  final int pluginApiVersion;
  final String protocol;
  final String transport;
  final String configKey;
  final String generatedFileSpecType;
  final List<String> capabilities;

  const $ZfaPluginContract({
    this.pluginApiVersion = kZfaPluginApiVersion,
    this.protocol = 'json-rpc',
    this.transport = 'stdio',
    this.configKey = 'zfa.yaml',
    this.generatedFileSpecType = 'GeneratedFileSpec',
    this.capabilities = const <String>['json-rpc', 'stdio'],
  });
}

/// Decodes a contract from its JSON [raw] wire form.
///
/// Returns the canonical [ZfaPluginContract] when [raw] is a map whose
/// `pluginApiVersion` equals [kZfaPluginApiVersion], and `null` for any other
/// input — a non-map payload, a mismatched version or a boundary violation —
/// so an incompatible plugin is refused at the boundary rather than loaded
/// against a protocol it does not implement.
///
/// The payload is still decoded through the generated boundary codec, so a
/// type-invalid field is refused; the version then identifies the ABI
/// completely, and the pinned descriptor is what a conforming plugin speaks.
ZfaPluginContract? tryDecodePluginContract(Object? raw) {
  if (raw is! Map<String, Object?>) return null;
  if (raw['pluginApiVersion'] != kZfaPluginApiVersion) return null;
  final decoded = ZfaPluginContract.fromWire(raw);
  return decoded.isOk ? const ZfaPluginContract() : null;
}
