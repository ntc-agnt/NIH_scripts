#!/usr/bin/env bash
# run-tests.sh — standard NTC test entrypoint (copy to tests/run-tests.sh in each repo).
#
# Contract (every repo's tests run the same way):
#   tests/run-tests.sh              # fast layers only: unit + golden (CI-safe, no cluster/network)
#   tests/run-tests.sh --all        # also e2e/ (real data, cluster/network — not for CI)
#   tests/run-tests.sh --layer unit # one layer
#   UPDATE_GOLDEN=1 tests/run-tests.sh --layer golden   # reviewed golden refresh
#
# Layout it expects (create only the layers your tool needs):
#   tests/unit/    *.bats | test_*.py | testthat/      fast, hermetic, no external data
#   tests/golden/  *.bats | ...                        deterministic output vs committed golden
#   tests/e2e/     run_*.sh                             real data on O2 (slow; --all only)
#   tests/_ntckit/                                      vendored kit (EO-owned; do not edit)
#   tests/fixtures/                                     tiny committed inputs + goldens
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export NTCKIT_DIR="$HERE/_ntckit"
LAYERS="unit golden"; INCLUDE_E2E=0
while [ $# -gt 0 ]; do case "$1" in
  --all) INCLUDE_E2E=1; shift;;
  --layer) LAYERS="$2"; shift 2;;
  *) echo "unknown arg: $1" >&2; exit 2;; esac; done
[ "$INCLUDE_E2E" = 1 ] && LAYERS="$LAYERS e2e"

rc=0; ran=0
have() { command -v "$1" >/dev/null 2>&1; }
note() { printf '>> %s\n' "$*"; }

for layer in $LAYERS; do
  d="$HERE/$layer"; [ -d "$d" ] || continue
  # bats (*.bats)
  if ls "$d"/*.bats >/dev/null 2>&1; then
    if have bats; then note "[$layer] bats"; bats "$d"/*.bats || rc=1; ran=1
    else note "[$layer] SKIP bats (not installed — see ntc-sandbox-bootstrap)"; fi
  fi
  # pytest (test_*.py / *_test.py)
  if ls "$d"/test_*.py "$d"/*_test.py >/dev/null 2>&1; then
    if have pytest; then note "[$layer] pytest"; ( cd "$HERE/.." && pytest -q "$d" ) || rc=1; ran=1
    else note "[$layer] SKIP pytest (not installed)"; fi
  fi
  # testthat (tests/<layer>/testthat/)
  if [ -d "$d/testthat" ]; then
    if have Rscript; then note "[$layer] testthat"
      Rscript -e "testthat::test_dir('$d/testthat', stop_on_failure=TRUE)" || rc=1; ran=1
    else note "[$layer] SKIP testthat (Rscript not found)"; fi
  fi
  # e2e shell runners
  if [ "$layer" = e2e ]; then
    for s in "$d"/run_*.sh; do [ -f "$s" ] || continue; note "[e2e] $s"; bash "$s" || rc=1; ran=1; done
  fi
done

[ "$ran" = 0 ] && { note "no runnable tests found for layers: $LAYERS"; }
[ "$rc" = 0 ] && note "ALL PASSED" || note "FAILURES (rc=$rc)"
exit $rc
