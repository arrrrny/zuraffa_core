## 8.0.0-dev.3

- Publishes from `master` on the lockstep `8.0.0-dev.N` line. Carries the
  merged `feat/issue-44` descriptor seam (wire `migrateWire` wrapped in
  try/catch at the decode seam) and the release-gate release tests
  (`dependency_boundary_test`, `wire_capability_matrix_test`).

## 8.0.0-dev.1

- Docs: comprehensive `README.md` — the kernel's surface (Result/AppFailure,
  use cases, signals, the normalized store, middleware, durability, proof
  harness), the CI constraints, and the fleet release process — with every code
  snippet verified against a running program.
- Example: runnable `example/` package that exercises the public surface end to
  end and asserts each outcome, plus `scripts/check_example.sh` as its gate.
- Release: add `LICENSE` (MIT), required before the package can be published.
  The `8.0.0-dev.N` carrier itself is cut by the fleet's mono-version publish
  scripts (`update_fleet.sh` / `publish_fleet.sh`), not by a hand version bump.

## 0.0.1

- Initial scaffold (pre-release line `8.0.0-dev.N` begins with the first published carrier).
