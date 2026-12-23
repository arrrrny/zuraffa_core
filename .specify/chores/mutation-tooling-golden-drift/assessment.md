# Chore Assessment: mutation tooling version golden drift

- **Slug**: mutation-tooling-golden-drift
- **Created**: 2026-12-23T22:08:48Z
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/525 (already filed by CI triage; no new issue created)
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

CI triage filed #525 after the `CI Gate` / `coverage` job failed on
`feat/issue-495`:

```
Expected: contains 'zuraffa_mutation_test: ^<n>.<n>.<n>'
Actual: 'name: zuraffa_core\n'
```

The `Actual` is the first line of the full `pubspec.yaml` string (the issue
body truncates at the first newline). The failing assertion lives in
`test/release/fast_pr_ci_test.dart` under
`mutation dependencies use the published replacement versions`.

## Summary

The test hardcodes the mutation tooling versions it expects in
`pubspec.yaml`, but those versions have been bumped several times without the
golden being updated. It currently expects `zuraffa_mutation_test: ^2.0.4` /
`zuraffa_mutation_gate: ^0.18.6` while `pubspec.yaml` carries `^2.0.5` /
`^0.18.7` (commit `7a936c3`). This is maintenance (a stale test golden), not a
runtime bug and not a new capability.

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so no
project principle constrains this change. The repository's AGENTS.md rules
apply: no generated files are touched, and analyze/format/test must be clean.

## Affected Paths

- `test/release/fast_pr_ci_test.dart:470` — expects `zuraffa_mutation_test:
  ^2.0.4`
- `test/release/fast_pr_ci_test.dart:471` — expects `zuraffa_mutation_gate:
  ^0.18.6`
- `pubspec.yaml:25,22` — the actual constraints (`^2.0.5`, `^0.18.7`), the
  source of truth the golden must match

## Proposed Approach

**Preferred**: align the two golden expectations with the constraints
actually declared in `pubspec.yaml` (`^2.0.5`, `^0.18.7`). Keep the assertion
shape as-is: it is a deliberate pin that forces a dependency bump to update
the golden consciously, and this chore is not the place to redesign that
tripwire.

**Alternatives**:
- Assert a caret-constraint shape (`^\s+zuraffa_mutation_test: \^\d+\.\d+\.\d+$`)
  instead of exact versions, which would end the recurrence but removes the
  deliberate pin and widens this chore's scope.

**Paths likely to change**:
- `test/release/fast_pr_ci_test.dart`

**Verification to run**:
- `dart format --set-exit-if-changed test/release/fast_pr_ci_test.dart`
- `dart analyze test/release/fast_pr_ci_test.dart`
- `dart test -j 2 test/release/fast_pr_ci_test.dart` (red before, green after)

## Risks & Considerations

- The exact-version pin will drift again at the next mutation tooling bump;
  the golden update belongs in that bump's PR (this recurrence is the
  underlying process gap, recorded here, not re-architected in this chore).
- The issue was opened from a stale feature branch (`feat/issue-495`); the
  same golden mismatch exists on `master`, so fixing it on `master` is the
  durable fix.

## Open Questions

- None. The failing assertion, its expected values and the actual pubspec
  values were all reproduced locally.
