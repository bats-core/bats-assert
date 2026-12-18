#!/usr/bin/env bats

load yq_helper

@test 'YAML and TOML assertions require an explicit implementation declaration' {
  unset BATSLIB_YQ_IMPLEMENTATION
  local assertion
  for assertion in assert_yaml refute_yaml assert_yaml_output refute_yaml_output \
    assert_toml refute_toml assert_toml_output refute_toml_output; do
    run yq_call "$assertion" true
    assert_failure 1
    assert_output --partial 'bats_require_yq mikefarah or bats_require_yq kislyuk'
  done
}

@test 'bats_require_yq() rejects unknown or missing declarations' {
  run bats_require_yq unknown
  assert_test_fail <<'ERR_MSG'

-- ERROR: bats_require_yq --
expected bats_require_yq mikefarah or bats_require_yq kislyuk
--
ERR_MSG
  run bats_require_yq
  assert_failure 1
}

@test 'YAML and TOML assertions reject an invalid declaration even if its failure was ignored' {
  bats_require_yq mikefarah
  bats_require_yq unknown 2>/dev/null || :
  run refute_toml 'n = 1' false
  assert_failure 1
  assert_output --partial 'bats_require_yq mikefarah or bats_require_yq kislyuk'
}

@test 'YAML and TOML assertions fail with installation instructions when yq is missing' {
  local implementation assertion
  for implementation in mikefarah kislyuk; do
    bats_require_yq "$implementation"
    for assertion in assert_yaml refute_yaml assert_yaml_output refute_yaml_output \
      assert_toml refute_toml assert_toml_output refute_toml_output; do
      run yq_without_programs yq_call "$assertion" false
      assert_failure 1
      assert_output --partial "$implementation yq is required; install it and add yq to PATH"
    done
  done
}

@test 'YAML and TOML assertions reject the other installed yq implementation' {
  require_yq
  if [[ "$TEST_YQ_IMPLEMENTATION" == mikefarah ]]; then
    bats_require_yq kislyuk
  else
    bats_require_yq mikefarah
  fi
  run refute_yaml 'n: 1' false
  assert_failure 1
  assert_output --partial 'does not match the declaration; install the declared implementation or change bats_require_yq'
}

@test 'the library loads without yq or a declaration' {
  unset BATSLIB_YQ_IMPLEMENTATION
  run yq_without_programs source "$BATS_TEST_DIRNAME/../load.bash"
  assert_test_pass
}

@test 'kislyuk TOML assertions fail with installation instructions when tomlq is missing' {
  require_yq
  [[ "$TEST_YQ_IMPLEMENTATION" == kislyuk ]] || skip 'kislyuk tomlq dependency'
  run yq_without_tomlq refute_toml 'n = 1' false
  assert_test_fail <<'ERR_MSG'

-- ERROR: refute_toml --
kislyuk tomlq is required for TOML assertions; install kislyuk yq and add tomlq to PATH, or set BATSLIB_TOMLQ to the program
--
ERR_MSG
}
