# Load shared dependencies and assertions.
load test_helper

require_yq() {
  local version
  version=$(yq --version 2>/dev/null) || skip 'yq is not installed'
  case "$version" in
    *github.com/mikefarah/yq/*) TEST_YQ_IMPLEMENTATION=mikefarah ;;
    'yq '[0-9]*) TEST_YQ_IMPLEMENTATION=kislyuk ;;
    *) skip 'neither mikefarah nor kislyuk yq is installed' ;;
  esac
  bats_require_yq "$TEST_YQ_IMPLEMENTATION"
}

yq_without_programs() {
  local isolated_path="$BATS_TEST_TMPDIR/no-yq"
  mkdir -p "$isolated_path"
  ln -s "$(command -v dirname)" "$isolated_path/dirname"
  ln -s "$(command -v cat)" "$isolated_path/cat"
  local PATH="$isolated_path"
  "$@"
}

# Invoke an explicit-input or captured-output assertion on a small document.
yq_call() {
  local assertion="$1" input='n: 1'
  shift
  [[ "$assertion" == *toml* ]] && input='n = 1'
  if [[ "$assertion" == *_output ]]; then
    output="$input" "$assertion" "$@"
  else
    "$assertion" "$input" "$@"
  fi
}

yq_without_tomlq() {
  local isolated_path="$BATS_TEST_TMPDIR/no-tomlq" program
  mkdir -p "$isolated_path"
  for program in yq jq cat; do
    ln -s "$(command -v "$program")" "$isolated_path/$program"
  done
  local PATH="$isolated_path"
  "$@"
}
