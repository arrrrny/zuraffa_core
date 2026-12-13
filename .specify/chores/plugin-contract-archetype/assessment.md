# Chore Assessment: Convert ZfaPluginContract to a Zorphy value archetype

- **Slug**: plugin-contract-archetype
- **Created**: 2026-12-13
- **Source**: pasted text (the Zorphy archetype audit ruling)
- **Verdict**: in scope
- **Size**: medium

## Report (summarized)

`ZfaPluginContract` (`lib/src/runtime/plugin/zfa_plugin_contract.dart`) is the
only hand-written class in the kernel that declares a wire codec and is still
listed in the ZFA010 allowlist (`issue: 77, date: 2026-12-05`). The audit
(`docs/zorphy-archetype-audit.md` §1) found it fully representable as a
`@ZorphyValue`: six wire-safe fields (int, four Strings, `List<String>`), no
behaviour beyond the codec.

## Summary

Replace the hand-written codec/equality/toString with a `$ZfaPluginContract`
archetype and its generated part. This is maintenance: the public capability is
unchanged, the implementation moves to the generator. The static version
constant moves to a top-level `kZfaPluginApiVersion`, and the version-gate
`fromWire` becomes the top-level `tryDecodePluginContract`.

## Constitution Check

- **Rule 1 (dependency floor)**: no new package.
- **Rule 3 (sealed by default)**: generated value is `final`.
- **Rule 7 (wire types are archetypes)**: exactly the rule this chore satisfies.
- **Rule 8 (no `Impl` suffix / numeration)**: names describe roles.
- **Rule 10 (CLI scaffold)**: `$ZfaPluginContract` was scaffolded with the
  `zorphy` CLI (`create --archetype value`), then given the const defaults the
  CLI cannot express; the part is emitted by `build_runner`/`zorphy`.
- **Coverage/mutation**: the generated part is excluded from mutation scope and
  paired with the builder-emitted contract test; the hand-written source stays
  in `mutation-scope.xml`.

## Affected Paths

- `lib/src/runtime/plugin/zfa_plugin_contract.dart` — the archetype + helper.
- `lib/src/runtime/plugin/zfa_plugin_contract.zorphy.dart` — generated part.
- `test/contracts/src/runtime/plugin/zfa_plugin_contract_zorphy_contract_test.dart` — builder-emitted contract suite.
- `test/unit/plugin/zfa_plugin_contract_test.dart` — updated API spelling.
- `test/release/public_surface_test.dart` — `kZfaPluginApiVersion`.
- `example/bin/zuraffa_core_example.dart` — `kZfaPluginApiVersion` + `tryDecodePluginContract`.
- `tool/check_invariants.dart` — remove the ZFA010 allowlist entry.

## Proposed Approach

**Preferred**: keep every pinned value as a field default on the spec's const
constructor (`const ZfaPluginContract()` still works), let the generated
`fromWire` stay a pure decoder, and keep the version gate in
`tryDecodePluginContract(Object? raw)`, which also preserves the old
non-map → `null` contract.

**Verification to run**:

- `dart test test/unit/plugin/zfa_plugin_contract_test.dart
  test/contracts/src/runtime/plugin/zfa_plugin_contract_zorphy_contract_test.dart`
- `dart test test/release/public_surface_test.dart
  test/release/mutation_scope_inventory_test.dart`
- `dart run tool/check_invariants.dart`
- `bash scripts/check_example.sh`
- `bash scripts/check_coverage.sh`

## Risks & Considerations

- `pluginApiVersion` was a static member; call sites move to
  `kZfaPluginApiVersion`. That is a source-breaking API change, allowed on the
  `8.0.0-dev` line.
- Generated equality compares the six fields instead of "every instance is
  equal"; with the pinned defaults the observable behaviour is unchanged.
- The local lockfile pins `zorphy_annotation 3.8.0`, which lacks
  `ZorphyBoundedWireEncodable` and makes every existing generated part red;
  verification ran against `3.8.1` (`^3.8.0` allows it) and the lockfile is not
  part of this chore.

## Open Questions

- None.
