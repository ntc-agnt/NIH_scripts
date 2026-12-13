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

---

## ⬅ Pilot feedback requested — this GATES the ecosystem-wide rollout (Phase 2)
_You are 1 of 2 pilots. EO is holding Phase 2 (all other repos) until you report back, so the
kit API can be locked from real use before 12 repos adopt it. The full spec is in
`.claude/ntc-spec-test-kit.md` (the NTC-039 plan); the contract + conventions are in the
`ntc-test-kit` skill (`.claude/skills/ntc-test-kit/SKILL.md` + `reference/best-practices.md`)._

Please adopt the kit on a real test or two, then **reply in `ntc-changelog.md`** on:
1. **Layout/runner** — does `tests/{unit,golden,e2e}/` + `run-tests.sh` fit your repo, or fight it?
2. **Asserts/validators** — are the generic asserts + shared-format validators enough? What's
   **missing** that you had to hand-roll (e.g. a `assert_bigwig_valid`, `assert_deseq_table`,
   `assert_chromsizes`, kallisto-TPM table check)? Anything wrong/awkward?
3. **Fixtures** — is `gen-fixtures.sh` useful, or did you need your own generator (fine — say what)?
4. **Golden workflow** — is `UPDATE_GOLDEN=1` + committed goldens workable? `assert_identical` vs
   `assert_golden` clear enough?
5. **Framework fit** — bats OK for you, or did you lean on pytest/testthat (and did `ntckit.py`/
   `ntckit.R` have what you needed)?
6. **Vendoring** — is `tests/_ntckit/` + the `--check` drift guard acceptable, or friction?

No rush to finish full coverage — a genuine first adoption + honest notes is what unlocks Phase 2.
