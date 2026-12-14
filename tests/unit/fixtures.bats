#!/usr/bin/env bats
# tests/unit/fixtures.bats
#
# Fast, hermetic guards on the repo's seeded generators: if these stop emitting
# spec-valid shared-format inputs, the golden byte-diffs above would be testing
# the wrong thing. No compiler needed -> safe for CI.
load ../helpers

MH_GEN="$BATS_TEST_DIRNAME/../../make_heatmap/tests/gen_data.pl"

@test "gen_data.pl hit file is a valid bedGraph (shared contract)" {
  skip_if ! command -v perl
  perl "$MH_GEN" --outdir "$TMP/fx" --seed 3 --ngenes 10 --nhits 200 >/dev/null 2>&1 || fail "generator"
  assert_bedgraph_valid "$TMP/fx/hits.G"
}

@test "gen_data.pl stranded gene list matches the formakeheatmap contract" {
  skip_if ! command -v perl
  perl "$MH_GEN" --outdir "$TMP/fx" --seed 3 --ngenes 10 --nhits 200 >/dev/null 2>&1 || fail "generator"
  assert_formakeheatmap_valid "$TMP/fx/genes_stranded.txt"
}

@test "gen_data.pl is deterministic for a fixed seed" {
  skip_if ! command -v perl
  perl "$MH_GEN" --outdir "$TMP/a" --seed 42 --ngenes 12 --nhits 300 >/dev/null 2>&1 || fail "gen a"
  perl "$MH_GEN" --outdir "$TMP/b" --seed 42 --ngenes 12 --nhits 300 >/dev/null 2>&1 || fail "gen b"
  assert_identical "$TMP/a/hits.G" "$TMP/b/hits.G"
}

@test "assert_near tolerates float noise where assert_eq would not" {
  # the kit's float discipline — relevant anywhere NIH output is averaged/scaled
  assert_near 0.1000001 0.1 1e-5
}
