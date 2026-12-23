# Load shared dependencies and assertions.
load test_helper

require_jq() {
  command -v jq >/dev/null 2>&1 || skip 'jq is not installed'
}

json_without_jq() {
  local no_jq_path="$BATS_TEST_TMPDIR/no-jq"
  mkdir -p "$no_jq_path"
  ln -s "$(command -v dirname)" "$no_jq_path/dirname"
  ln -s "$(command -v cat)" "$no_jq_path/cat"
  local PATH="$no_jq_path"
  "$@"
}
