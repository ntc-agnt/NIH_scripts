# Brief — adopt the shared test kit (NTC-039, pilot)
_From EO · 2026-12-13 · overlay + tests scaffold; your tool code & branches untouched._

**Why you.** You already have the strongest golden suites in the ecosystem (`*/tests/gen_*.pl`
+ `run_harness.sh`/`run_benchmark.sh` + byte-diff of the `*_optimized` binaries). This pilot
brings that under the shared kit so every repo tests the same way.

**What's in place** (branch `claude/test-kit-adopt`): `tests/_ntckit/` (vendored kit — **EO-owned,
do not edit**), `tests/{unit,golden}/example.bats` (generic, currently GREEN), `tests/run-tests.sh`,
`.github/workflows/tests.yml`. Run: `tests/run-tests.sh` (fast) · `--all` (e2e) ·
`UPDATE_GOLDEN=1 ... --layer golden` (reviewed golden refresh).

**Your actions:**
1. **Wrap your existing byte-diff in `assert_identical`** — the `*_optimized` byte-identity checks are
   a perfect fit; call them from a `tests/golden/<tool>.bats` that builds the binary (or skips with
   `skip_if ! test -x <bin>`), runs original + optimized on a `gen_*.pl` fixture, and
   `assert_identical opt_out orig_out`.
2. Keep the `gen_*.pl` generators (they predate the kit's `gen-fixtures.sh` and make tool-specific
   inputs) — just call them from the `.bats` and assert via the kit.
3. Replace `tests/{unit,golden}/example.bats` with your real cases; put binary builds behind the
   test or in `tests/e2e/`.
4. Note completion in `ntc-changelog.md`. **Don't edit `tests/_ntckit/`** — CI runs `sync-testkit.sh
   --check`; change the kit in ntc-ecosystem-context and ping EO.
