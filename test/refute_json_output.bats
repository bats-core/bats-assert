#!/usr/bin/env bats

load json_helper

@test 'refute_json_output() [--slurp] <expression>: returns 1 with an installation diagnostic when jq is missing' {
  run printf '%s' '{}'
  run json_without_jq refute_json_output true
  assert_test_fail <<'ERR_MSG'

-- ERROR: refute_json --
jq is required for JSON assertions; install jq and add it to PATH
--
ERR_MSG
}

@test 'refute_json_output() [--slurp] <expression>: returns 1 and displays jq diagnostics for a runtime error' {
  require_jq
  run printf '%s' '{}'
  run refute_json_output 'error("synthetic failure")'
  assert_test_fail <<'ERR_MSG'

-- jq failed (exit status 5) --
expression : error("synthetic failure")
json       : {}
output     : jq: error (at <stdin>:1): synthetic failure
--
ERR_MSG
}

@test 'refute_json_output() [--slurp] <expression>: returns 0 if all expressions produce nonmatches' {
  require_jq
  run printf '%s' '{"name":"synthetic","items":[1,2]}'
  run refute_json_output '.name == "missing"' '.items | length == 1'
  assert_test_pass
}

@test 'refute_json_output() [--slurp] <expression>: returns 0 if every slurped expression produces a nonmatch' {
  require_jq
  run printf '%s' $'{"n":1}\n{"n":2}'
  run refute_json_output --slurp 'length == 1' '.[1].n == 3'
  assert_test_pass
}

@test 'refute_json_output() --slurp <expression> <expression>: returns 1 when a later expression fails on captured output' {
  require_jq
  run printf '%s\n' '{"n":1}' '{"n":2}'
  run refute_json_output --slurp 'length == 1' '.[1].n == 2'
  assert_test_fail <<'ERR_MSG'

-- json matches --
expression (1 lines):
  .[1].n == 2
json (2 lines):
  {"n":1}
  {"n":2}
output (1 lines):
  true
--
ERR_MSG
}
