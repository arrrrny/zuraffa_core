## Summary

Converts `ZfaPluginContract` to a `@ZorphyValue` archetype, removing the last hand-written wire codec from this file and its ZFA010 allowlist entry. The public capability is unchanged: `const ZfaPluginContract()` still works (every field carries a const default), and the version gate moves to a top-level `tryDecodePluginContract(Object? raw)` that keeps the old non-map → `null` contract. The static `pluginApiVersion` becomes the top-level `kZfaPluginApiVersion`.

## Changes

- `lib/src/runtime/plugin/zfa_plugin_contract.dart` — `$ZfaPluginContract` archetype (scaffolded with the `zorphy` CLI), const defaults, `tryDecodePluginContract`.
- `lib/src/runtime/plugin/zfa_plugin_contract.zorphy.dart` — generated part (`zorphy:zorphy`).
- `test/contracts/src/runtime/plugin/zfa_plugin_contract_zorphy_contract_test.dart` — emitted by `zorphy:zorphy_contract_test`.
- `test/unit/plugin/zfa_plugin_contract_test.dart` — `kZfaPluginApiVersion`, generated `fromWire` result, `tryDecodePluginContract` cases (mismatch, non-map, boundary violation).
- `test/release/public_surface_test.dart`, `example/bin/zuraffa_core_example.dart` — updated call sites.
- `tool/check_invariants.dart` — ZFA010 allowlist entry removed.
- `pubspec.lock` — `zorphy_annotation` 3.8.0 → 3.8.1. The lock paired the 3.8.1 generator with the 3.8.0 annotation runtime, which does not declare `ZorphyBoundedWireEncodable`; every generated part the 3.8.1 emitter produces failed to analyze. The constraint already allowed it (`^3.8.0`).
- `.specify/chores/plugin-contract-archetype/{assessment,implement}.md` — chore record.

## Verification

- `dart analyze --fatal-infos lib test/unit/plugin test/release/public_surface_test.dart tool/check_invariants.dart` → No issues found.
- `dart test test/unit/plugin/zfa_plugin_contract_test.dart test/contracts/src/runtime/plugin/zfa_plugin_contract_zorphy_contract_test.dart` → 15 passed.
- `dart test test/release/public_surface_test.dart test/release/mutation_scope_inventory_test.dart` → 44 passed.
- `dart run tool/check_invariants.dart` → OK.
- `bash scripts/check_example.sh` → all example checks passed.
- `bash scripts/check_coverage.sh` → pending in the local run; CI is authoritative.

Closes #77's remaining `ZfaPluginContract` entry.
