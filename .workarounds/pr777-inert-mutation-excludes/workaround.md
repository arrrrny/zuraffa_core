# PR #777 inert mutation excludes workaround

## Why

The focused release/conformance slice found five stale `<regex>` exclusions in `mutation-scope.xml`. The patterns named the old `_PluralOperands.o.i % 10`, `% 100`, and `% 1000000` source shape, but current plural arithmetic uses `o.i % BigInt.from(...)` and `o.f % ...` through the current CLDR implementation.

Tracking issue: https://github.com/arrrrny/zuraffa_core/issues/822

## What

- Removed the five inert Euclidean-modulo regex entries from `mutation-scope.xml`:
  - `o\.i % 10 `
  - `final int mod10 = o\.i % 10;`
  - `o\.i % 10 : o\.f % 10`
  - `\? o\.i % 100 :`
  - `o\.i % 1000000 `
- Replaced the old equivalent-mutant comment with a short source-shape-neutral note.
- No mutation rule or test assertion was weakened.

## Proper implementation plan

- Keep equivalent-mutant excludes anchored to live source text.
- Run the inert-exclude inventory test after any plural-rule source reshaping.
- Re-prove or delete exclusion entries when the source shape changes.

## Exit criteria

- [x] `test/release/mutation_scope_inventory_test.dart` passes: 20/20.
- [x] The release/conformance slice passes: 576 passed, 1 skipped.
- [x] Issue #822 is closed with verification evidence.
