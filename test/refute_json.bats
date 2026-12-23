#!/usr/bin/env bats

load json_helper

@test 'refute_json() <json> [--slurp] <expression>: returns 1 with an installation diagnostic when jq is missing' {
  run json_without_jq refute_json '{}' true
  assert_test_fail <<'ERR_MSG'

-- ERROR: refute_json --
jq is required for JSON assertions; install jq and add it to PATH
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 with a usage diagnostic when no expression is given' {
  run refute_json '{}'
  assert_test_fail <<'ERR_MSG'

-- ERROR: refute_json --
expected JSON and at least one jq expression
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 and displays jq diagnostics for invalid JSON' {
  require_jq
  run jq -e true <<< '{'
  test "$status" -eq 5
  local jq_error="$output"
  run refute_json '{' true
  assert_test_fail <<ERR_MSG

-- jq failed (exit status 5) --
expression : true
json       : {
output     : $jq_error
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 and displays jq diagnostics for a runtime error' {
  require_jq
  run refute_json '{}' 'error("synthetic failure")'
  assert_test_fail <<'ERR_MSG'

-- jq failed (exit status 5) --
expression : error("synthetic failure")
json       : {}
output     : jq: error (at <stdin>:1): synthetic failure
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 and displays multiline jq diagnostics for an invalid expression' {
  require_jq
  run jq -e '.foo(' <<< '{}'
  test "$status" -eq 3
  local jq_error="$output" jq_lines="${#lines[@]}"
  jq_error="${jq_error//$'\n'/$'\n  '}"
  run refute_json '{}' '.foo('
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

@test 'refute_json() <json> [--slurp] <expression>: stops after the first jq error' {
  require_jq
  run refute_json '{}' 'error("first error")' 'error("must not run")'
  assert_test_fail <<'ERR_MSG'

-- jq failed (exit status 5) --
expression : error("first error")
json       : {}
output     : jq: error (at <stdin>:1): first error
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 immediately when the first expression fails' {
  require_jq
  run refute_json '{}' true false
  assert_test_fail <<'ERR_MSG'

-- json matches --
expression : true
json       : {}
output     : true
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 1 when a later expression fails' {
  require_jq
  run refute_json '{}' false true
  assert_test_fail <<'ERR_MSG'

-- json matches --
expression : true
json       : {}
output     : true
--
ERR_MSG
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 for false' {
  require_jq
  run refute_json '{}' false
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 for null' {
  require_jq
  run refute_json '{}' null
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 for empty' {
  require_jq
  run refute_json '{}' empty
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 if all expressions produce nonmatches' {
  require_jq
  run refute_json '{"name":"synthetic","items":[1,2]}' '.name == "missing"' '.items | length == 1'
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 if every slurped expression produces a nonmatch' {
  require_jq
  run refute_json $'{"n":1}\n{"n":2}' --slurp 'length == 1' '.[1].n == 3'
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: returns 0 for empty input without slurp' {
  require_jq
  run refute_json '' true
  assert_test_pass
}

@test 'refute_json() <json> [--slurp] <expression>: uses the last jq result to decide whether an expression matches' {
  require_jq
  run refute_json '{}' 'true, false'
  assert_test_pass
}
