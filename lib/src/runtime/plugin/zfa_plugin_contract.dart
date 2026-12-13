import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_plugin_contract.zorphy.dart';

/// The single source of truth for the plugin ABI version.
///
/// Pinned to `1`: the first versioned external-plugin seam. Bump this — and
/// only this — when the [GeneratedFileSpec] protocol changes incompatibly.
const int kZfaPluginApiVersion = 1;

/// A version-pinned plugin contract descriptor.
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
ZfaPluginContract? tryDecodePluginContract(Object? raw) {
  if (raw is! Map<String, Object?>) return null;
  if (raw['pluginApiVersion'] != kZfaPluginApiVersion) return null;
  final decoded = ZfaPluginContract.fromWire(raw);
  return decoded.isOk ? decoded.getOrThrow() : null;
}
