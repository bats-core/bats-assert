#!/usr/bin/env bats

load json_helper

@test 'assert_json() <json> [--slurp] <expression>: returns 1 with an installation diagnostic when jq is missing' {
  run json_without_jq assert_json '{}' true
  assert_test_fail <<'ERR_MSG'

-- ERROR: assert_json --
jq is required for JSON assertions; install jq and add it to PATH
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 with a usage diagnostic when no expression is given' {
  run assert_json '{}'
  assert_test_fail <<'ERR_MSG'

-- ERROR: assert_json --
expected JSON and at least one jq expression
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 and displays jq diagnostics for invalid JSON' {
  require_jq
  run jq -e true <<< '{'
  test "$status" -eq 5
  local jq_error="$output"
  run assert_json '{' true
  assert_test_fail <<ERR_MSG

-- jq failed (exit status 5) --
expression : true
json       : {
output     : $jq_error
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 and displays jq diagnostics for a runtime error' {
  require_jq
  run assert_json '{}' 'error("synthetic failure")'
  assert_test_fail <<'ERR_MSG'

-- jq failed (exit status 5) --
expression : error("synthetic failure")
json       : {}
output     : jq: error (at <stdin>:1): synthetic failure
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 and displays multiline jq diagnostics for an invalid expression' {
  require_jq
  run jq -e '.foo(' <<< '{}'
  test "$status" -eq 3
  local jq_error="$output" jq_lines="${#lines[@]}"
  jq_error="${jq_error//$'\n'/$'\n  '}"
  run assert_json '{}' '.foo('
  assert_test_fail <<ERR_MSG

-- jq failed (exit status 3) --
expression (1 lines):
  .foo(
json (1 lines):
  {}
output ($jq_lines lines):
  $jq_error
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: stops after the first jq error' {
  require_jq
  run assert_json '{}' 'error("first error")' 'error("must not run")'
  assert_test_fail <<'ERR_MSG'

-- jq failed (exit status 5) --
expression : error("first error")
json       : {}
output     : jq: error (at <stdin>:1): first error
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 immediately when the first expression fails' {
  require_jq
  run assert_json '{}' false true
  assert_test_fail <<'ERR_MSG'

-- json does not match --
expression : false
json       : {}
output     : false
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 when a later expression fails' {
  require_jq
  run assert_json '{}' true false
  assert_test_fail <<'ERR_MSG'

-- json does not match --
expression : false
json       : {}
output     : false
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 for false' {
  require_jq
  run assert_json '{}' false
  assert_test_fail <<'ERR_MSG'

-- json does not match --
expression : false
json       : {}
output     : false
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 for null' {
  require_jq
  run assert_json '{}' null
  assert_test_fail <<'ERR_MSG'

-- json does not match --
expression : null
json       : {}
output     : null
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 for empty' {
  require_jq
  run assert_json '{}' empty
  local empty=''
  assert_test_fail <<ERR_MSG

-- json does not match --
expression : empty
json       : {}
output     : $empty
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: returns 0 if all expressions match, including zero and an empty string' {
  require_jq
  run assert_json '{"name":"synthetic","items":[1,2]}' '.name == "synthetic"' '.items | length == 2' '0' '""'
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: returns 1 for empty input without slurp' {
  require_jq
  run assert_json '' true
  local empty=''
  assert_test_fail <<ERR_MSG

-- json does not match --
expression : true
json       : $empty
output     : $empty
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: uses the last jq result to decide whether an expression matches' {
  require_jq
  run assert_json '{}' 'false, true'
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: preserves JSON strings containing backslashes' {
  require_jq
  run assert_json '"a\\nb"' '. == "a\\nb"'
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: preserves JSON strings beginning with a dash' {
  require_jq
  run assert_json '"-n"' '. == "-n"'
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: allows loading the library without jq' {
  run json_without_jq source "$BATS_TEST_DIRNAME/../load.bash"
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: writes failure diagnostics to stderr' {
  require_jq
  bats_require_minimum_version 1.5.0
  run --separate-stderr assert_json '{"n":1}' '.n == 2'
  test "$status" -eq 1
  test "$output" = ''
  test "$stderr" = '-- json does not match --
expression : .n == 2
json       : {"n":1}
output     : false
--'
}

@test 'assert_json() <json> [--slurp] <expression>: displays multiline JSON input on failure' {
  require_jq
  run assert_json $'{\n  "n": 1\n}' '.n == 2'
  assert_test_fail <<'ERR_MSG'

-- json does not match --
expression (1 lines):
  .n == 2
json (3 lines):
  {
    "n": 1
  }
output (1 lines):
  false
--
ERR_MSG
}

@test 'assert_json() <json> [--slurp] <expression>: collects an input stream into one array with --slurp' {
  require_jq
  run assert_json $'{"n":1}\n{"n":2}' --slurp 'length == 2' 'map(.n) == [1,2]'
  assert_test_pass
}

@test 'assert_json() <json> [--slurp] <expression>: collects an empty stream into an empty array with --slurp' {
  require_jq
  run assert_json '' --slurp '. == []'
  assert_test_pass
}
