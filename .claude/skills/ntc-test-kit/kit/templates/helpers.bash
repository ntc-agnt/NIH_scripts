# tests/helpers.bash — load this at the top of every .bats file:
#     load ../helpers        # bats resolves ../helpers.bash relative to the test dir
# It wires the vendored kit + a per-test hermetic tmpdir.
_NTCKIT="${NTCKIT_DIR:-$BATS_TEST_DIRNAME/../_ntckit}"
# shellcheck source=/dev/null
source "$_NTCKIT/lib/ntckit.bash"
: "${FIXTURES:=$BATS_TEST_DIRNAME/../fixtures}"
gen() { bash "$_NTCKIT/fixtures/gen-fixtures.sh" "$@"; }   # seeded fixtures
setup()    { TMP="$(ntckit_tmpdir)"; }                     # $TMP: isolated per test
teardown() { ntckit_rmtmp "${TMP:-}"; }                    # bats runs this in the test shell
