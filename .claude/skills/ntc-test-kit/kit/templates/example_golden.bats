#!/usr/bin/env bats
# tests/golden/example.bats — template. Golden = "output == known-good".
# First time (or after an intended change): UPDATE_GOLDEN=1 tests/run-tests.sh --layer golden
# then review + commit tests/fixtures/golden/*. Thereafter it fails on any drift.
load ../helpers

@test "formakeheatmap output matches committed golden" {
  # Replace this gen line with your real step producing a deterministic file:
  gen formakeheatmap --seed 5 --rows 4 > "$TMP/out.txt"
  assert_formakeheatmap_valid "$TMP/out.txt"     # contract first
  assert_golden "$TMP/out.txt" "$FIXTURES/golden/formakeheatmap.golden"
}
