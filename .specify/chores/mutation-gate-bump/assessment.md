# Chore Assessment: Held dependency bump zuraffa_mutation_gate 0.19.0

- **Slug**: mutation-gate-bump
- **Created**: 2026-12-25T19:05:00Z
- **Source**: pasted text — arrrrny/zuraffa_core issue #554 (https://github.com/arrrrny/zuraffa_core/issues/554)
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

Issue #554 (chore, spotted during zuraffa_core 8.0.0-dev.67 release prep, §1c
declared↔resolved alignment via `dart pub outdated`):

Held by the constraint (cannot reach without a pubspec.yaml edit):
`zuraffa_mutation_gate: 0.18.7 (locked) → 0.19.0`. Resolvable — a constraint
edit away; the `^0.18.7` caret caps at `<0.19.0`; bump the constraint to
`^0.19.0` or `0.19.0`. NOT Latest-only — Resolvable == Latest == 0.19.0.

Lock-stale but NOT constraint-held (reachable by `dart pub upgrade`, no pubspec
edit needed): zorphy 3.11.2 → 3.11.4, zorphy_annotation 3.11.2 → 3.11.4,
zuraffa_ci 1.5.7 → 1.5.8, zuraffa_mutation_test 2.0.5 → 2.0.7, transitive
petitparser 7.3.0 → 7.4.0, xml 7.2.0 → 7.4.0.

The issue scopes the chore explicitly: "it tracks the constraint-held bump for a
chore. The lock-stale set can be picked up by a routine `dart pub upgrade`."

## Summary

Bump the dev-dependency constraint on `zuraffa_mutation_gate` from `^0.18.7` to
`^0.19.0` in the root `pubspec.yaml` so the lock can resolve 0.19.0, and re-resolve
(`dart pub get`) so `pubspec.lock` records it. It is a chore, not a bug or feature:
nothing in runtime behavior changes; the dependency floor for runtime packages
(`zorphy_annotation`, `meta`, `logging`) is untouched — this is a dev_dependency
used by the merge gate and release tooling.

## Constitution Check

No `.specify/constitution.md` exists in this checkout; the repo `AGENTS.md` is the
authority. Honored: rule 9 (`dart analyze --fatal-infos` / `dart test` clean per
commit), the dependency-floor rule (runtime deps unchanged — this is a
dev_dependency), and the CI gates (analyze/format/test). No principle is violated.

## Affected Paths

- `pubspec.yaml:21` — `zuraffa_mutation_gate: ^0.18.7` → `^0.19.0` (the constraint edit)
- `pubspec.lock` — re-resolved by `dart pub get`; records `zuraffa_mutation_gate 0.19.0`
- `test/release/fast_pr_ci_test.dart:471` — pins the exact string
  `zuraffa_mutation_gate: ^0.18.7`; must move to `^0.19.0` with the constraint or the suite reds

## Proposed Approach

**Preferred**: edit `pubspec.yaml:21` to `^0.19.0`; run `dart pub get` to re-resolve
the lock to 0.19.0; update the pinned string in `fast_pr_ci_test.dart` in the same
commit; red-first: flip the test expectation before touching pubspec.yaml so the
failing assertion is captured, then make it green.

**Alternatives**:
- `0.19.0` exact pin — rejected; the repo convention is caret constraints everywhere
  (e.g. `^0.18.7`), and `^0.19.0` keeps patch updates flowing.
- Broad `dart pub upgrade` to also pick up the lock-stale set — rejected as out of
  scope: the issue routes that set to routine `dart pub upgrade` and scopes this
  chore to the constraint-held bump only.

**Paths likely to change**:
- `pubspec.yaml`, `pubspec.lock`, `test/release/fast_pr_ci_test.dart`

**Verification to run**:
- Red: `dart test test/release/fast_pr_ci_test.dart` before the pubspec edit (fails on
  the `^0.19.0` expectation).
- Green: same command after the pubspec edit + `dart pub get` (lock shows 0.19.0).
- `dart analyze --fatal-infos` and `dart format --set-exit-if-changed` on the touched
  paths; full `dart test -j 2` once before the final PR push (per the implement loop).
- Heavy mutation gate deferred to the merge task (forklift#1184 — implement tasks
  never own the whole-suite/mutation gate).

## Risks & Considerations

- Low. Dev-only dependency bump; the runtime floor and public surface are untouched.
- The one real trap: `test/release/fast_pr_ci_test.dart:471` pins the literal
  constraint string — forgetting it leaves a red suite that the bump itself causes.
- `^0.19.0` (not `0.19.0`) matches repo convention and allows 0.19.x patches.

## Open Questions

- None. The issue is unambiguous; the only judgment call (constraint form
  `^0.19.0` vs exact `0.19.0`) is settled by repo convention (caret).
