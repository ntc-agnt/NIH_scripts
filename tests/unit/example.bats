#!/usr/bin/env bats
# tests/unit/example.bats — template. Delete and replace with your tool's units.
load ../helpers

@test "generated bedGraph satisfies the shared contract" {
  gen bedgraph --seed 1 --rows 5 > "$TMP/in.bg"
  assert_bedgraph_valid "$TMP/in.bg"
}

@test "assert_near tolerates float noise, assert_eq would not" {
  assert_near 0.1000001 0.1 1e-5
}

@test "my transform preserves row count (example of a tool-specific unit)" {
  gen bedgraph --seed 7 --rows 8 > "$TMP/in.bg"
  # Replace the next line with the real step under test:
  cp "$TMP/in.bg" "$TMP/out.bg"
  assert_eq "$(wc -l < "$TMP/in.bg")" "$(wc -l < "$TMP/out.bg")" "row count changed"
}
