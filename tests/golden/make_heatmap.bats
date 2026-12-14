#!/usr/bin/env bats
# tests/golden/make_heatmap.bats
#
# make_heatmap's core correctness contract: every make_heatmap_optimized*.cpp build
# must be BYTE-IDENTICAL to the reference make_heatmap.cpp across the mode matrix,
# and the threaded build must be byte-identical at every -t. This wraps the repo's
# existing seeded fixtures (make_heatmap/tests/gen_data.pl) and byte-diff
# (run_harness.sh) in the shared kit's assert_identical.
#
# Layout-robust: it builds and checks WHATEVER make_heatmap_optimized*.cpp exist,
# so it keeps working after the consolidation (single make_heatmap_optimized.cpp)
# lands on this branch from prod.
#
# Deterministic + hermetic; needs g++ (skips cleanly without it). Not in CI's hot
# path concern: compiles once per file via setup_file.
load ../helpers

MH_DIR="$BATS_TEST_DIRNAME/../../make_heatmap"
GEN="$MH_DIR/tests/gen_data.pl"

setup_file() {
  command -v g++  >/dev/null 2>&1 || return 0   # @tests skip_if g++ below
  command -v perl >/dev/null 2>&1 || return 0
  local B="$BATS_FILE_TMPDIR"
  export MH_REF="$B/mh_ref" MH_FX="$B/fx" MH_CANDS=""
  g++ -O3 -std=c++11 -pthread -o "$MH_REF" "$MH_DIR/make_heatmap.cpp" -lpthread \
      2>"$B/ref.build" || { export MH_BUILD_FAIL="ref ($(tail -1 "$B/ref.build"))"; return 0; }
  local src name cands=""
  for src in "$MH_DIR"/make_heatmap_optimized*.cpp; do
    [ -e "$src" ] || continue
    name="$(basename "$src" .cpp)"
    g++ -O3 -std=c++11 -pthread -o "$B/$name" "$src" -lpthread \
        2>"$B/$name.build" || { export MH_BUILD_FAIL="$name ($(tail -1 "$B/$name.build"))"; return 0; }
    cands="$cands $B/$name"
  done
  export MH_CANDS="${cands# }"
  perl "$GEN" --outdir "$MH_FX" --seed 7 --ngenes 60 --nhits 20000 >/dev/null 2>&1 \
      || export MH_BUILD_FAIL="fixtures"
}

# guard every @test: skip without a compiler, fail loudly on a build/fixture error.
_mh_ready() {
  skip_if ! command -v g++
  [ -z "${MH_BUILD_FAIL:-}" ] || { echo "setup_file failed: $MH_BUILD_FAIL" >&2; return 1; }
  [ -n "${MH_CANDS:-}" ] || skip "no make_heatmap_optimized*.cpp present"
}

# _mh_run <outfile> <binary> <arg...>   (arg tokens: OUT -> outfile, @f -> $MH_FX/f)
_mh_run() {
  local out="$1" bin="$2"; shift 2
  local a=() tok
  for tok in "$@"; do
    case "$tok" in
      OUT) a+=("$out") ;;
      *@*) a+=("${tok//@/$MH_FX/}") ;;
      *)   a+=("$tok") ;;
    esac
  done
  ( cd "$TMP" && "$bin" "${a[@]}" >/dev/null 2>&1 ) \
      || fail "nonzero exit: $(basename "$bin") ${a[*]}"
}

# reference vs every candidate, identical argv, byte-identical output.
_mh_identical() {
  local name="$1"; shift
  _mh_run "$TMP/$name.ref" "$MH_REF" "$@"
  assert_nonempty "$TMP/$name.ref"
  local cand bn
  for cand in $MH_CANDS; do
    bn="$(basename "$cand")"
    _mh_run "$TMP/$name.$bn" "$cand" "$@"
    assert_identical "$TMP/$name.$bn" "$TMP/$name.ref"
  done
}

@test "G format, physical length, total (float summation)" {
  _mh_ready
  _mh_identical Gphys -h G -b c -s b -l p -a p -d p -- @hits.G @genes_stranded.txt OUT 0 100 20
}

@test "b format, bed3 (integer values)" {
  _mh_ready
  _mh_identical bbed3 -h b -b c -s b -l p -a p -d p -- @hits.b @genes_stranded.txt OUT 0 100 20
}

@test "value=average, gene-scaled length, gene-direction" {
  _mh_ready
  _mh_identical Gavg -v a -h G -b c -s b -l p -a s -d g -- @hits.G @genes_stranded.txt OUT -500 50 25
}

@test "-p/-m plus/minus split, same-strand" {
  _mh_ready
  _mh_identical pmSame -p @hits_plus.G -m @hits_minus.G -h G -s s -b c -l s -a s -d g -- @genes_stranded.txt OUT -300 30 21
}

@test "variable bins (-b v)" {
  _mh_ready
  _mh_identical varBins -h G -b v -s b -l p -a p -d p @hits.G @genes_stranded.txt OUT 50
}

@test "messy input (track/CRLF/bad lines) parses identically" {
  _mh_ready
  _mh_identical messy -h G -b c -s b -l p -a p -d p -- @hits_messy.G @genes_stranded.txt OUT -300 50 20
}

@test "empty result (bins far from any hit)" {
  _mh_ready
  _mh_identical empty -h G -b c -s b -l p -a p -d p -- @hits.G @genes_stranded.txt OUT 9000000 100 5
}

@test "threaded build is byte-identical across -t 1 / 2 / 4" {
  _mh_ready
  local cand bn
  for cand in $MH_CANDS; do
    bn="$(basename "$cand")"
    _mh_run "$TMP/$bn.t1" "$cand" -h G -b c -s b -l p -a p -d p -t 1 -- @hits.G @genes_stranded.txt OUT 0 100 20
    _mh_run "$TMP/$bn.t2" "$cand" -h G -b c -s b -l p -a p -d p -t 2 -- @hits.G @genes_stranded.txt OUT 0 100 20
    _mh_run "$TMP/$bn.t4" "$cand" -h G -b c -s b -l p -a p -d p -t 4 -- @hits.G @genes_stranded.txt OUT 0 100 20
    assert_identical "$TMP/$bn.t2" "$TMP/$bn.t1"
    assert_identical "$TMP/$bn.t4" "$TMP/$bn.t1"
  done
}
