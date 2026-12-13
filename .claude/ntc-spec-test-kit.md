# NTC-039 — Test standardization across repos (the `ntc-test-kit`)

_Owner: EO · Status: Phase 0 (kit drafted) · 2026-12-13_

## Goal
Give every NTC tool repo **one shared way to test** — common asserts, shared-format
validators, golden-compare, seeded fixtures, a standard layout + runner + CI — so repos stop
re-inventing test plumbing (2026-12 survey: **5 incompatible assert dialects, byte-identity
reinvented in 5 repos, 3 languages, 4 directory idioms, 0 CI**). Keep what is genuinely common
in one place; leave the tool-specific oracle in each repo.

## Non-goals / guardrails
- **`smartSlurm/development_sandbox` (slurmless) is EXEMPT.** It is the most elaborate harness in
  the ecosystem and the engine's co-versioned test bed. Do **not** retrofit the kit onto it. The
  smartSlurm agent **deliberately opted out of bats** and keeps its home-grown harness (confirmed
  2026-12-13) — intentional, and bats is the standard only for the *other* repos. New *consumers* of
  smartSlurm still test their drivers with the kit; DAG/orchestration behavior stays in
  development_sandbox as today.
- **Don't force one language.** R tools test in testthat, python in pytest, bash/C in bats. The kit
  is a thin domain layer on each, not a new framework.
- **Don't gate CI on real data.** e2e/smoke stays on O2; CI runs only fast, hermetic layers.
- **Prod stays overlay-free.** The runnable kit is vendored into `tests/_ntckit/` (repo proper), not
  `.claude/`, so it survives the prod-propagation overlay strip and runs on the cluster.
- **EO builds the kit (machinery); specialists adopt it in their repos (NTC-037).** Golden-output
  changes carry an NTC-016 "affects results?" note.

## Architecture (decided)
| Concern | Decision | Why |
|---|---|---|
| Frameworks | **bats-core** (bash) · **testthat** (R) · **pytest** (python) | accepted standards; TAP/discovery/teardown for free |
| NTC layer | `ntckit.{bash,R,py}` — generic asserts + shared-format validators + golden + fixtures | the only genuinely common, write-once part |
| Distribution | **vendored** into `tests/_ntckit/` via `scripts/sync-testkit.sh`; EO owns canonical | matches the overlay-stamping model; prod/cluster-safe; no submodule pain |
| Drift control | `sync-testkit.sh --check` in CI + a `VERSION` stamp | vendored copies can't silently diverge |
| Guidance | `.claude/skills/ntc-test-kit/` (overlay, agent-facing) | stays out of prod |

## What the kit ships (drafted, Phase 0)
```
.claude/skills/ntc-test-kit/
  SKILL.md                      agent guidance (when/how)
  reference/best-practices.md   conventions, pitfalls, NTC assessment
  kit/
    lib/ntckit.bash             generic asserts, assert_near (float!), domain validators,
                                assert_golden/assert_identical, ntckit_tmpdir (hermetic)
    lib/ntckit.R                expect_near / expect_formakeheatmap / expect_golden_table (tolerance)
    lib/ntckit.py               assert_near / assert_*_valid / assert_golden (pytest)
    fixtures/gen-fixtures.sh     SEEDED (Park-Miller) generators: bedgraph | formakeheatmap |
                                gtf | chromsizes | metadata-csv
    templates/                  run-tests.sh · helpers.bash · ci.yml · example_unit.bats
scripts/sync-testkit.sh         vendor / --check drift
```
**Common (kit):** generic asserts, the shared-format validators (`assert_bedgraph_valid`,
`assert_formakeheatmap_valid`, `assert_gtf_valid`), golden helpers, seeded fixture generators,
layout, runner, CI. **Tool-specific (stays in repo):** the oracle (what "correct" is), tool-unique
fixtures (TapeStation `.scn`, kallisto TPMs), the subject of each transform assertion, real-data e2e.

## Standard layout & runner contract
```
tests/
  run-tests.sh      tests/run-tests.sh | --all (+e2e) | --layer <unit|golden|e2e>
  helpers.bash      loads kit + per-test tmpdir
  _ntckit/          vendored (EO-owned; CI --check guards drift)
  fixtures/         tiny committed inputs + goldens
  unit/   *.bats | test_*.py | testthat/     fast, hermetic, CI
  golden/ ...                                deterministic vs committed golden
  e2e/    run_*.sh                           real data, O2 only, --all
```
Golden refresh is explicit + reviewed: `UPDATE_GOLDEN=1 tests/run-tests.sh --layer golden`.

## Per-repo migration (from the survey)
| Repo | Today | Target work | Effort | Priority |
|---|---|---|---|---|
| **smartSlurm** | development_sandbox (mature) | **EXEMPT** — no change | — | — |
| **NIH_scripts** | 5× gen+golden (strong) | wrap byte-diff in `assert_identical`; adopt layout/runner/CI | low | high (quick win, proves golden path) |
| **peakMorph** | 20× `*_validate_synthetic.py` (uniform) | drop in `ntckit.py` + pytest layout + runner | low | medium |
| **prepareBrowser** | py gen+fingerprint+byte_identity | fold into `golden/` with `assert_golden`; adopt layout | low-med | high (proves py golden) |
| **RNAseqMapping** | tiered e2e/regression/unified | map regression→golden/unit; keep e2e; adopt helpers | medium | medium |
| **ChIPseq** | e2e + harness_ext.sh | keep e2e; add unit/golden (manifest parse, track gen); helpers | medium | medium |
| **proTSScall** | downsample + R equivalence | unit (dominant select) + golden; testthat + `ntckit.R` | medium | medium |
| **Expression-Matching** | R benchmark/qc | testthat unit (matcher) + golden; `ntckit.R` | medium | medium |
| **pipeline2** | 1 unit test | build unit/golden from near-zero | med-high | medium |
| **GGA, TSScall, pauseIndex, DOBBE_F** | none | greenfield: bootstrap `tests/` from templates; unit for format/decision logic | medium | high (format emitters/consumers) |
| **Genome_Onboarding, metagene, utilities, ntc_env** | none | greenfield; lower-risk, later | medium | low |

## Rollout phases
- **Phase 0 (EO, done):** author kit + this plan + backlog; self-smoke-tested (deterministic fixtures,
  asserts, validators, golden create/match/mismatch all pass).
- **Phase 1 (EO, pilot):** wire `ntc-test-kit` into `SHARED_SKILLS` (make-repo-stub.sh); pilot on **2
  repos** — one existing-suite adoption (**NIH_scripts** or **prepareBrowser**) + one greenfield
  bootstrap (**pauseIndex** or **GGA**). Validate bats/pytest/testthat in the sandbox + the CI template
  + `sync-testkit --check`. Lock the kit API from pilot feedback.
- **Phase 2 (specialists, via EO briefs):** file a per-repo adoption brief (NTC-037); specialists adopt
  the kit, port asserts, move fixtures under `tests/fixtures/`, add CI. Ordered by the priority column.
- **Phase 3 (enforce):** CI `tests` becomes a required check (human sets branch protection per NTC-034);
  `sync-testkit --check` blocks drift; add the co-versioning rule ("behavior change ships with its test")
  to `docs/update-workflow.md`.

## Best practices baked in (full list: `reference/best-practices.md`)
Layered pyramid (unit→golden→integration→e2e) · golden-master for legacy scientific code · **float
comparison with tolerance, never byte** · seeded/hermetic fixtures · reviewed `UPDATE_GOLDEN` · test the
contract not the binary · CI on fast layers · coverage as guide not target · tests co-versioned with
behavior. Pitfalls guarded: fragmentation, float byte-compare, non-hermetic/order-dependence, unseeded
flakiness, silent golden overwrite, no-CI rot, testing the dependency, mock-Slurm sprawl, overlay-coupled
tests.

## Open decisions for the user
1. **Confirm the framework choice** (bats/testthat/pytest + thin layer) vs extending smartSlurm's
   home-grown style ecosystem-wide. _Rec: the frameworks — it's the accepted convention and less to maintain._
2. **Confirm vendored distribution** (`tests/_ntckit/`) vs git submodule vs an installed package.
   _Rec: vendored — matches overlay stamping, prod/cluster-safe, no submodule friction._
3. **Pick the 2 pilot repos.** _Rec: NIH_scripts (adoption) + GGA or pauseIndex (greenfield)._
4. **When to make CI a required check** (Phase 3 — needs the NTC-034 human branch-protection step).
