# Testing best practices for NTC pipelines — conventions, pitfalls, where we stand

Scientific/bioinformatics CLI pipelines (bash drivers over C/Perl/R/python + external
aligners, mostly O2-bound) have a well-established testing playbook. This is that playbook,
adapted, plus an honest read on how the NTC repos currently measure up (2026-12 survey).

## 1. The layered model (adapted test pyramid)
Many fast + hermetic at the bottom, few slow + real at the top:

| Layer | What | Speed / where | Framework |
|---|---|---|---|
| **unit** | pure transforms, parsers, coordinate/strand/format logic, arg handling | ms, hermetic, CI | bats / pytest / testthat |
| **golden (characterization)** | "output == known-good" for deterministic steps/binaries | fast, CI | `assert_golden` / `assert_identical` |
| **integration** | step DAG, rerun/resume, resource estimation | mock-Slurm, off-cluster | **development_sandbox** (not this kit) |
| **e2e / smoke** | one tiny real dataset end-to-end | slow, **O2 only** | `tests/e2e/run_*.sh` |

Rule of thumb: ~70% unit+golden, the rest integration+e2e. Don't invert it.

## 2. Accepted conventions (what good looks like)
- **Golden-master / characterization testing** (Feathers): for legacy scientific code whose
  "spec" is "what it currently emits," freeze a known-good output on a tiny fixture and diff.
  *This is correct and NTC already does it well (NIH `*_optimized` byte-diff).*
- **One assertion vocabulary.** DRY asserts, shared across repos. *NTC has 5 dialects → the kit fixes this.*
- **Numerical tolerance for floats.** Compare with an epsilon; never `==` or byte-compare a float.
  Genomics/stats output varies by BLAS/platform/version. Use `assert_near`/`expect_near`.
- **Deterministic, seeded fixtures.** Synthetic inputs must be reproducible (fixed RNG seed),
  small, and committed. Prefer synthetic over real-data for unit/golden.
- **Hermetic tests.** Each test in its own tmpdir, no shared mutable state, no order dependence,
  no network in unit/golden. Clean up on exit.
- **Machine-readable output.** bats emits TAP; pytest/testthat have standard reporters → CI can parse.
  *Hand-rolled runners that only echo are hard to gate on.*
- **Reviewed golden updates.** Regenerate goldens only via an explicit `UPDATE_GOLDEN=1`, and
  review the golden diff in the PR. Never auto-overwrite on mismatch.
- **Test the contract, not the dependency.** Assert your glue and the shared-format outputs;
  don't re-test that STAR aligns or samtools sorts.
- **CI on every push** for the fast layers; keep slow/real-data/cluster tests out of CI but runnable on O2.
- **Coverage is a guide, not a target.** Especially for bash — chasing % produces brittle, low-value tests.
- **Co-version tests with behavior.** A step whose behavior changes ships with the test that would
  have caught the regression (mirrors the smartSlurm↔slurmless co-versioning rule, scaled down).

## 3. Common pitfalls (and the kit's guard)
| Pitfall | Symptom | Guard |
|---|---|---|
| **Fragmented harnesses** | 5 assert dialects, byte-compare reinvented 5× | shared `ntckit.*` lib |
| **Byte-comparing floats** | tests pass on build box, fail elsewhere (BLAS/rounding) | `assert_near`; `assert_identical` reserved for deterministic binaries |
| **Non-hermetic / order-dependent** | pass alone, fail in suite; writes to CWD | `ntckit_tmpdir` + per-test `setup` |
| **Unseeded random fixtures** | flaky; "works on retry" | seeded `gen-fixtures.sh` |
| **Silent golden overwrite** | regressions hidden as "updated expected" | `UPDATE_GOLDEN=1` only, PR-reviewed |
| **No CI** | tests exist but rot; break unnoticed | `ci.yml` runs fast layers on every push |
| **Testing the binary** | slow, re-tests STAR/bowtie2, flaky on tool updates | assert the glue + format contract |
| **Mock-Slurm sprawl** | each rAP repo invents fake sbatch, drifts from engine | orchestration tested in development_sandbox |
| **Real-data e2e as a gate** | needs genome+network; blocks CI; non-reproducible | e2e is `--all`/O2 only, never CI-blocking |
| **Overlay-coupled tests** | tests source `.claude/...`, break on prod (overlay stripped) | kit vendored to `tests/_ntckit/` (repo proper) |

## 4. Where NTC stands (honest assessment, 2026-12)
**Doing right:** the *kinds* of testing are correct — golden-master (NIH), tiered e2e/regression
(RNAseqMapping), per-script validation (peakMorph), equivalence tests (proTSScall), and smartSlurm's
`development_sandbox` is a genuinely strong, mature harness (mock sbatch/sacct, `assert_near`, valid/
invalid-bash checks, ~64 blocks). Synthetic-fixture generation is the right instinct.

**Gaps / risks:**
1. **Fragmentation** — 5 incompatible assert vocabularies, byte-identity reinvented in 5 repos,
   3 languages, 4 directory idioms. Maintenance tax + specialists re-learn per repo. *(kit's main target)*
2. **No CI anywhere** — tests aren't enforced, so they bit-rot. *(ci.yml)*
3. **No shared float-tolerance discipline** — byte-identity is used widely; fine for deterministic
   C (NIH), but a hazard if copied to R/stats outputs (DESeq2, MatchIt, pausing index). *(assert_near)*
4. **No standard runner/output contract** — can't uniformly gate in CI. *(run-tests.sh + bats TAP)*
5. **No golden-update protocol** — risk of silent overwrite or bitrot. *(UPDATE_GOLDEN)*
6. **Hand-rolled instead of a standard framework** — reinvents discovery/TAP/teardown that
   bats-core/testthat/pytest give for free. *(adopt the frameworks; keep only the domain layer)*

**Net:** right kinds of tests, one excellent harness, but missing the shared infrastructure,
enforcement, and numerical discipline that keep a multi-repo suite from fragmenting and from
producing false pass/fail. The kit supplies exactly that thin shared layer and nothing more.
