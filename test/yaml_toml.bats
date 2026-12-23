#!/usr/bin/env bats

load yq_helper

setup() {
  require_yq
}

@test 'YAML and TOML assertions accept matching expressions and refute nonmatches' {
  local format input
  for format in yaml toml; do
    input='name: synthetic'
    [[ "$format" == toml ]] && input='name = "synthetic"'
    run "assert_$format" "$input" '.name == "synthetic"' '.name != "missing"'
    assert_test_pass
    run "refute_$format" "$input" '.name == "missing"' '.name == "other"'
    assert_test_pass
  done
}

@test 'YAML and TOML output assertions forward captured input and expressions' {
  local format
  for format in yaml toml; do
    if [[ "$format" == yaml ]]; then
      run printf '%s\n' 'name: synthetic'
    else
      run printf '%s\n' 'name = "synthetic"'
    fi
    run "assert_${format}_output" '.name == "synthetic"' '.name != "missing"'
    assert_test_pass
    run printf '%s\n' 'name = "synthetic"'
    [[ "$format" == yaml ]] && run printf '%s\n' 'name: synthetic'
    run "refute_${format}_output" '.name == "missing"' '.name == "other"'
    assert_test_pass
  done
}

@test 'YAML and TOML assertions distinguish false null and no result from errors' {
  local format expression input
  for format in yaml toml; do
    input='n: 1'
    [[ "$format" == toml ]] && input='n = 1'
    for expression in false null 'select(false)'; do
      run "refute_$format" "$input" "$expression"
      assert_test_pass
      run "assert_$format" "$input" "$expression"
      assert_failure 1
      assert_output --partial "$format does not match"
    done
  done
}

@test 'YAML and TOML assertions reject malformed input in both directions and output forms' {
  local format direction suffix
  for format in yaml toml; do
    for direction in assert refute; do
      for suffix in '' _output; do
        if [[ -n "$suffix" ]]; then
          run printf '%s' '['
          run "${direction}_${format}${suffix}" true
        else
          run "${direction}_${format}" '[' true
        fi
        assert_failure 1
        assert_output --partial 'failed (exit status'
        assert_output --partial '['
      done
    done
  done
}

@test 'YAML and TOML assertions reject broken expressions in every public form' {
  local format direction suffix input
  for format in yaml toml; do
    input='n: 1'
    [[ "$format" == toml ]] && input='n = 1'
    for direction in assert refute; do
      for suffix in '' _output; do
        if [[ -n "$suffix" ]]; then
          run printf '%s' "$input"
          run "${direction}_${format}${suffix}" '.n('
        else
          run "${direction}_${format}" "$input" '.n('
        fi
        assert_failure 1
        assert_output --partial 'failed (exit status'
        assert_output --partial '.n('
      done
    done
  done
}

@test 'YAML and TOML assertions reject runtime errors instead of passing refutations' {
  local expression='error("synthetic failure")' format input
  if [[ "$TEST_YQ_IMPLEMENTATION" == mikefarah ]]; then
    expression="load(\"$BATS_TEST_TMPDIR/does-not-exist\")"
  fi
  for format in yaml toml; do
    input='n: 1'
    [[ "$format" == toml ]] && input='n = 1'
    run "refute_$format" "$input" "$expression" false
    assert_failure 1
    assert_output --partial 'failed (exit status'
    assert_output --partial "$expression"
  done
}

@test 'YAML and TOML assertions stop at the first unmet expression' {
  run assert_yaml 'n: 1' false true
  assert_test_fail <<'ERR_MSG'

-- yaml does not match --
expression : false
yaml       : n: 1
output     : false
--
ERR_MSG
  run refute_toml 'n = 1' false true false
  assert_test_fail <<'ERR_MSG'

-- toml matches --
expression : true
toml       : n = 1
output     : true
--
ERR_MSG
}

@test 'YAML and TOML failure diagnostics preserve the original document on stderr' {
  bats_require_minimum_version 1.5.0
  run --separate-stderr assert_yaml $'# synthetic comment\nn: 1' '.n == 2'
  test "$status" -eq 1
  test "$output" = ''
  test "$stderr" = '-- yaml does not match --
expression (1 lines):
  .n == 2
yaml (2 lines):
  # synthetic comment
  n: 1
output (1 lines):
  false
--'
}

@test 'YAML and TOML assertions require an expression after optional slurp' {
  run assert_yaml 'n: 1'
  assert_failure 1
  assert_output --partial 'expected YAML and at least one yq expression'
  run refute_toml 'n = 1' --slurp
  assert_failure 1
  assert_output --partial 'expected TOML and at least one yq expression'
}

@test 'YAML and TOML assertions forward slurp and multiple expressions in every public form' {
  local format input count assertion expression direction suffix first
  for format in yaml toml; do
    input=$'n: 1\n---\nn: 2' count=2
    [[ "$format" == toml ]] && { input='n = 1'; count=1; }
    expression="length == $count"
    [[ "$TEST_YQ_IMPLEMENTATION" == mikefarah ]] && expression="[.] | length == $count"
    for direction in assert refute; do
      first=true
      [[ "$direction" == refute ]] && first=false
      for suffix in '' _output; do
        assertion="${direction}_${format}${suffix}"
        if [[ -n "$suffix" ]]; then
          run printf '%s' "$input"
          run "$assertion" --slurp "$first" "$expression"
        else
          run "$assertion" "$input" --slurp "$first" "$expression"
        fi
        if [[ "$direction" == assert ]]; then
          assert_test_pass
        else
          assert_failure 1
          assert_output --partial "$format matches"
        fi
      done
    done
  done
}

@test 'YAML assertions keep warnings out of results and successful diagnostics' {
  [[ "$TEST_YQ_IMPLEMENTATION" == mikefarah ]] || skip 'mikefarah warning handling'
  local input=$'base: &base {n: 1}\nitem: {<<: *base}'
  run assert_yaml "$input" '.item.n == 1'
  assert_test_pass
  run refute_yaml "$input" '.item.n == 2'
  assert_test_pass
  run assert_yaml "$input" '.item.n == 2'
  assert_failure 1
  refute_output --partial 'WARN'
  assert_output --partial 'false'
}

@test 'YAML assertions do not treat an error exit of 4 as no result' {
  [[ "$TEST_YQ_IMPLEMENTATION" == kislyuk ]] || skip 'jq error exit status'
  run refute_yaml 'n: 1' 'halt_error(4)'
  assert_failure 1
  assert_output --partial 'yq failed (exit status 4)'
}

@test 'YAML and TOML assertions work as direct commands' {
  assert_yaml 'n: 1' '.n == 1'
  refute_toml 'n = 1' '.n == 2'
  run printf '%s' 'n: 1'
  assert_yaml_output '.n == 1'
  run printf '%s' 'n = 1'
  refute_toml_output '.n == 2'
}

@test 'YAML and TOML assertions support nounset in a fresh shell' {
  # shellcheck disable=SC2016 # Parameters belong to the fresh shell.
  run "$BASH" -uc 'source "$1"; bats_require_yq "$2"; assert_yaml "n: 1" ".n == 1" && refute_toml "n = 1" ".n == 2"' \
    bash "$BATS_TEST_DIRNAME/../load.bash" "$TEST_YQ_IMPLEMENTATION"
  assert_test_pass
}
