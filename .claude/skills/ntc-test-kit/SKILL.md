---
name: ntc-test-kit
description: Use when writing, running, or standardizing tests in ANY NTC tool repo — adding a unit/golden/e2e test, adopting the shared assert/validator helpers, generating fixtures for the shared formats (bedGraph, formakeheatmap, GTF, metadata CSV), wiring the standard tests/ layout + run-tests.sh runner + CI, or comparing output to a golden. Rides bats-core (bash) / testthat (R) / pytest (python); adds a thin NTC domain layer. NOT for smartSlurm's development_sandbox harness (that predates this and stays as-is). Aliases: test kit, testing standard, assertions, golden test, fixtures, run-tests, CI tests.
---

# ntc-test-kit — standardized testing across NTC repos

**What this is.** One shared, EO-owned testing layer so every tool repo tests the same
way instead of each re-inventing asserts, golden-compare, and fixtures (the 2026-12 survey
found 5 incompatible assert dialects and byte-identity reinvented 5×). It is a **thin domain
layer on established frameworks** — not a new framework:

| language | framework (accepted standard) | NTC layer |
|---|---|---|
| bash | **bats-core** (TAP output, discovery, setup/teardown) | `lib/ntckit.bash` |
| R | **testthat** | `lib/ntckit.R` |
| python | **pytest** | `lib/ntckit.py` |

**Exempt:** smartSlurm `development_sandbox/` (slurmless). It is the most elaborate harness
in the ecosystem and the engine's co-versioned test bed — do **not** retrofit it onto this kit.
The smartSlurm agent **deliberately chose not to use bats** and keeps its own home-grown harness;
that's fine and intentional — bats is the standard for the *other* repos, not smartSlurm. New
*consumers* of smartSlurm still test their own drivers with this kit; orchestration/DAG behavior
is tested in development_sandbox as today.

## The standard layout (per repo)
```
tests/
  run-tests.sh         # standard entrypoint (copied from kit/templates/)
  helpers.bash         # loads the kit + per-test tmpdir (bats)
  _ntckit/             # VENDORED kit (EO-owned; never hand-edit) — survives to prod/cluster
  fixtures/            # tiny committed inputs + goldens
  unit/   *.bats | test_*.py | testthat/   # fast, hermetic, no external data/cluster
  golden/ ...                              # deterministic output vs committed golden
  e2e/    run_*.sh                         # real data on O2 (slow; `--all` only, never CI)
```
Run: `tests/run-tests.sh` (fast layers) · `tests/run-tests.sh --all` (+e2e) ·
`UPDATE_GOLDEN=1 tests/run-tests.sh --layer golden` (reviewed golden refresh).

## What's common vs tool-specific
- **Common (the kit):** generic asserts (`assert_eq/assert_rc/assert_near/...`), the
  **shared-format validators** (`assert_bedgraph_valid`, `assert_formakeheatmap_valid`,
  `assert_gtf_valid`), the golden helper (`assert_golden`/`assert_identical`), the
  seeded **fixture generators** (`gen-fixtures.sh bedgraph|formakeheatmap|gtf|chromsizes|metadata-csv`),
  the layout, the runner, and the CI template.
- **Tool-specific (stays in the repo):** the *oracle* (what "correct" is for your tool —
  TSS calls, dominant selection, pausing-index ratios, eRNA peaks, peak morphology, DE numbers),
  tool-unique fixtures (TapeStation `.scn`, kallisto TPM tables), the subject of each transform
  assertion, and the real-data e2e body.

## Golden rules (see `reference/best-practices.md` for the full list + pitfalls)
1. **Test the contract, not the binary.** Assert on the shared-format outputs; don't re-test STAR/bowtie2.
2. **Never byte-compare floats.** Use `assert_near` (bash) / `expect_near` (R) / `assert_near` (py);
   byte/`assert_identical` is only for deterministic C/binary output (e.g. NIH `*_optimized`).
3. **Hermetic + seeded.** Each test in its own `ntckit_tmpdir`; fixtures are seeded (reproducible).
4. **Goldens change only via `UPDATE_GOLDEN=1`,** reviewed in the PR diff — never auto-overwrite.
5. **Fast layers in CI; cluster/real-data stays on O2.**

## Adopting the kit in a repo
1. `scripts/sync-testkit.sh <repo-checkout>` → vendors `tests/_ntckit/`.
2. Copy `kit/templates/{run-tests.sh,helpers.bash,ci.yml}` into `tests/` and `.github/workflows/`.
3. Port the repo's existing asserts to the shared ones; move fixtures under `tests/fixtures/`.
4. CI runs `sync-testkit.sh --check` to block drift in the vendored copy.

The kit is VENDORED into the repo proper (not `.claude/`) so it runs on the cluster and in CI
where the overlay is stripped. EO owns the canonical copy and regenerates vendored copies.
