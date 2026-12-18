#!/usr/bin/env bats

load yq_helper

# Run a command with a PATH holding the tools the assertions use, but no yq or tomlq.
without_yq_on_path() {
  local isolated_path="$BATS_TEST_TMPDIR/no-yq-path" program
  mkdir -p "$isolated_path"
  for program in cat dirname mktemp rm; do
    ln -sf "$(command -v "$program")" "$isolated_path/$program"
  done
  local PATH="$isolated_path"
  "$@"
}

# Write a stand-in program that reports VERSION and records its calls.
fake_program() {
  local path="$BATS_TEST_TMPDIR/$1" version="$2"
  printf '#!%s\nprintf "%%s\\n" "$*" >> "%s.calls"\nif [[ "$1" == --version ]]; then printf "%%s\\n" "%s"; else printf "true\\n"; fi\n' \
    "$BASH" "$path" "$version" > "$path"
  chmod +x "$path"
}

@test 'BATSLIB_YQ selects the yq program instead of yq on PATH' {
  local implementation version
  for implementation in mikefarah kislyuk; do
    version='yq (https://github.com/mikefarah/yq/) version v4.53.6'
    [[ "$implementation" == kislyuk ]] && version='yq 3.4.3'
    fake_program "yq-$implementation" "$version"
    bats_require_yq "$implementation"
    BATSLIB_YQ="$BATS_TEST_TMPDIR/yq-$implementation" run without_yq_on_path assert_yaml 'n: 1' '.n == 1'
    assert_test_pass
    run grep -c -- '.n == 1' "$BATS_TEST_TMPDIR/yq-$implementation.calls"
    assert_output 1
  done
}

@test 'BATSLIB_TOMLQ selects the kislyuk tomlq program instead of tomlq on PATH' {
  fake_program yq 'yq 3.4.3'
  fake_program tomlq 'tomlq 3.4.3'
  bats_require_yq kislyuk
  BATSLIB_YQ="$BATS_TEST_TMPDIR/yq" BATSLIB_TOMLQ="$BATS_TEST_TMPDIR/tomlq" \
    run without_yq_on_path assert_toml 'n = 1' '.n == 1'
  assert_test_pass
  run grep -c -- '.n == 1' "$BATS_TEST_TMPDIR/tomlq.calls"
  assert_output 1
  run grep -c -- '.n == 1' "$BATS_TEST_TMPDIR/yq.calls"
  assert_output 0
}

@test 'without BATSLIB_YQ and BATSLIB_TOMLQ the programs come from PATH' {
  fake_program yq 'yq 3.4.3'
  fake_program tomlq 'tomlq 3.4.3'
  bats_require_yq kislyuk
  unset BATSLIB_YQ BATSLIB_TOMLQ
  PATH="$BATS_TEST_TMPDIR:$PATH" run assert_yaml 'n: 1' '.n == 1'
  assert_test_pass
  PATH="$BATS_TEST_TMPDIR:$PATH" run assert_toml 'n = 1' '.n == 1'
  assert_test_pass
  run grep -c -- '.n == 1' "$BATS_TEST_TMPDIR/yq.calls" "$BATS_TEST_TMPDIR/tomlq.calls"
  assert_output - <<OUT
$BATS_TEST_TMPDIR/yq.calls:1
$BATS_TEST_TMPDIR/tomlq.calls:1
OUT
}

@test 'a missing BATSLIB_YQ or BATSLIB_TOMLQ program fails with instructions' {
  fake_program yq 'yq 3.4.3'
  bats_require_yq kislyuk
  BATSLIB_YQ="$BATS_TEST_TMPDIR/missing" run assert_yaml 'n: 1' true
  assert_failure 1
  assert_output --partial 'kislyuk yq is required; install it and add yq to PATH, or set BATSLIB_YQ to the program'
  BATSLIB_YQ="$BATS_TEST_TMPDIR/yq" BATSLIB_TOMLQ="$BATS_TEST_TMPDIR/missing" run without_yq_on_path assert_toml 'n = 1' true
  assert_failure 1
  assert_output --partial 'kislyuk tomlq is required for TOML assertions; install kislyuk yq and add tomlq to PATH, or set BATSLIB_TOMLQ to the program'
}
