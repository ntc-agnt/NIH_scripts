#!/usr/bin/env bats
# tests/golden/extract_fragments.bats
#
# extract_fragments_optimized.pl contract (README_optimized.md):
#   * bedGraph output (-o g) -> BYTE-IDENTICAL to extract_fragments.pl
#   * BED output      (-o b) -> SAME SET of lines as the original AND deterministic
#                               (byte-stable across repeated optimized runs)
# Wraps the repo's seeded PE generator (extract_fragments/tests/gen_fragments.pl)
# and the run_benchmark.sh checks in the shared kit's assert_identical.
#
# perl + coreutils only; hermetic. The original does `use DBI` unconditionally
# (only used on the -r UCSC path, never exercised here) -> a no-op DBI stub lets
# it compile on hosts without DBI.
load ../helpers

EF_DIR="$BATS_TEST_DIRNAME/../../extract_fragments"
ORIG="$EF_DIR/extract_fragments.pl"
OPT="$EF_DIR/extract_fragments_optimized.pl"
GEN="$EF_DIR/tests/gen_fragments.pl"

setup_file() {
  export EF_STUB="$BATS_FILE_TMPDIR/stublib"
  mkdir -p "$EF_STUB"
  printf 'package DBI;\n1;\n' > "$EF_STUB/DBI.pm"
  export PERL5LIB="$EF_STUB${PERL5LIB:+:$PERL5LIB}"
}

_ef_ready() {
  skip_if ! command -v perl
  [ -f "$OPT" ] || skip "no extract_fragments_optimized.pl"
}

@test "bedGraph output is byte-identical to the original" {
  _ef_ready
  perl "$GEN" --format bowtie --out "$TMP/in.txt" --pairs 1500 --seed 7 >/dev/null 2>&1 || fail "generator"
  mkdir -p "$TMP/o" "$TMP/c"
  ( cd "$TMP/o" && perl "$ORIG" -o g "$TMP/in.txt" out >/dev/null 2>&1 ) || fail "orig nonzero exit"
  ( cd "$TMP/c" && perl "$OPT"  -o g "$TMP/in.txt" out >/dev/null 2>&1 ) || fail "optimized nonzero exit"
  assert_nonempty "$TMP/o/out.bedGraph"
  assert_identical "$TMP/c/out.bedGraph" "$TMP/o/out.bedGraph"
}

@test "SAM input: bedGraph output is byte-identical to the original" {
  _ef_ready
  perl "$GEN" --format sam --out "$TMP/in.sam" --pairs 1200 --seed 9 >/dev/null 2>&1 || fail "generator"
  mkdir -p "$TMP/o" "$TMP/c"
  ( cd "$TMP/o" && perl "$ORIG" -o g "$TMP/in.sam" out >/dev/null 2>&1 ) || fail "orig nonzero exit"
  ( cd "$TMP/c" && perl "$OPT"  -o g "$TMP/in.sam" out >/dev/null 2>&1 ) || fail "optimized nonzero exit"
  assert_nonempty "$TMP/o/out.bedGraph"
  assert_identical "$TMP/c/out.bedGraph" "$TMP/o/out.bedGraph"
}

@test "BED output is deterministic and the same line-set as the original" {
  _ef_ready
  perl "$GEN" --format bowtie --out "$TMP/in.txt" --pairs 1500 --seed 11 >/dev/null 2>&1 || fail "generator"
  mkdir -p "$TMP/o" "$TMP/c1" "$TMP/c2"
  ( cd "$TMP/o"  && perl "$ORIG" -o b "$TMP/in.txt" out >/dev/null 2>&1 ) || fail "orig nonzero exit"
  ( cd "$TMP/c1" && perl "$OPT"  -o b "$TMP/in.txt" out >/dev/null 2>&1 ) || fail "opt run 1 nonzero exit"
  ( cd "$TMP/c2" && perl "$OPT"  -o b "$TMP/in.txt" out >/dev/null 2>&1 ) || fail "opt run 2 nonzero exit"
  assert_nonempty "$TMP/o/out.bed"
  # deterministic: optimized is byte-stable across runs
  assert_identical "$TMP/c1/out.bed" "$TMP/c2/out.bed"
  # same set: sorted equality with the original (BED order may differ by design)
  LC_ALL=C sort "$TMP/o/out.bed"  > "$TMP/orig.sorted"
  LC_ALL=C sort "$TMP/c1/out.bed" > "$TMP/opt.sorted"
  assert_identical "$TMP/opt.sorted" "$TMP/orig.sorted"
}
