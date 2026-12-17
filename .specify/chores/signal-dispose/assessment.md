# Chore Assessment: ZfaSignal.dispose()

- **Slug**: signal-dispose
- **Created**: 2026-12-17
- **Source**: https://github.com/arrrrny/zuraffa_core/issues/390
- **Verdict**: in scope
- **Size**: small

## Report (verbatim or summarized)

`ZfaSignal<T>` has no `dispose()`, so a controller that owns one cannot
release its reactive island while the controller itself is still referenced.
Measured on `8.0.0-dev.45`: `ZfaComputed` and `ZfaEffect` both declare
`dispose()`; `ZfaSignal` does not. `_OwnerState` is reached through a global
`Expando` keyed on the owner, and `_Owned` registers every node in it, so while
the owner is alive every node it created (and every node subscribed to it)
stays reachable. `zuraffa_codegen`'s controller emitter therefore emits an
empty dispose, and `zuraffa_codegen#868` cannot emit `_state.dispose()`
because the kernel type has no such member.

## Summary

Adds a `dispose()` to the kernel's `ZfaSignal` so an owner can release one
signal early: idempotent, reverse-detaches from subscribers, clears the
subscriber set and detaches from the owner's node list. Reading or writing
`value` afterwards throws a `StateError`, matching `ZfaComputed`. This is a
chore: nothing is broken, the capability is missing from an otherwise
symmetrical primitive trio.

## Constitution Check

`.specify/memory/constitution.md` is still the unfilled template, so no
project-specific principle constrains this beyond `AGENTS.md`: sealed/final
public types (rule 3), typed failures only (rule 4), `dart analyze
--fatal-infos` clean and `dart test` green (rule 9), 100% mutation kill on
every hand-written source (ZFC-017), and the public API golden `api.txt`
regenerated in the same PR.

## Affected Paths

- `lib/src/runtime/signals/zfa_signals.dart` — `ZfaSignal` gains `_disposed`,
  the getter/setter guards and `dispose()`.
- `test/unit/signals/zfa_signal_test.dart` — idempotency, read-after-dispose,
  write-after-dispose.
- `test/unit/proof/zfa_signal_leak_detector_test.dart` — `ZfaSignalLeakDetector`
  proof: a disposed signal is reclaimed while its owner stays alive, and a
  disposed signal releases its subscribers while the signal stays alive.
- `api.txt` — the public API golden gains `dispose (method: void Function())`.

## Proposed Approach

**Preferred**: mirror `ZfaComputed.dispose()` exactly, including the
reverse-detach loop, because clearing `_subscribers` alone leaves every
dependent's `_dependencies` edge pointing at the disposed signal and the leak
detector would still report it retained. Guard both `value` accessors with
`_disposed`, throwing the same `StateError` shape `ZfaComputed` uses so a
generated controller's `_state.dispose()` compiles and behaves uniformly.

**Verification to run**:
- `dart test -j 2 test/unit/signals/ test/unit/proof/`
- `dart analyze --fatal-infos` on the touched paths
- `dart format --set-exit-if-changed` on the touched paths
- `dart run api_summary --check --allow-non-public-types`
- mutation survey of `lib/src/runtime/signals/zfa_signals.dart`

## Risks & Considerations

- A behavioral change to `value` after disposal is a new `StateError` path;
  no existing caller disposes a signal, so nothing regresses (grep: no
  `ZfaSignal` dispose call exists before this change).
- The subscriber reverse-detach must stay mutation-covered; the leak proof
  tests pin both directions.

## Open Questions

- None: the issue body names the file, the semantics and the acceptance
  criteria.
