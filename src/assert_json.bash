# assert_json
# ===========
#
# Summary: Fail if JSON does not match every jq expression.
#
# Usage: assert_json <json> [--slurp] <expression> [<expression> ...]
#
# Options:
#   <json>          The JSON input to evaluate.
#   --slurp         Read the input stream into a single array.
#   <expression>    A jq expression, evaluated with jq -e.
#
# Requires jq only when called, not when loading the library.
# The last result of each expression determines whether it matches:
# false, null and no output do not match; other values match.
# A missing jq or a jq error fails the assertion with a diagnostic.
#
#   ```bash
#   assert_json '{"name":"example","items":[1,2]}' \
#     '.name == "example"' '.items | length == 2'
#   assert_json $'1\n2' --slurp '. == [1,2]'
#   ```
#
# IO:
#   STDERR - the expression, JSON and jq output, on failure
# Globals:
#   none
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including jq and usage errors
assert_json() {
  __batslib_json_check assert_json "$@"
}

# refute_json
# ===========
#
# Summary: Fail if JSON matches any jq expression.
#
# Usage: refute_json <json> [--slurp] <expression> [<expression> ...]
#
# Options and jq requirements are the same as for assert_json.
# Only false, null and no output count as nonmatches; jq errors fail.
#
#   ```bash
#   refute_json '{"name":"example"}' '.name == "missing"'
#   ```
#
# IO:
#   STDERR - the expression, JSON and jq output, on failure
# Globals:
#   none
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including jq and usage errors
refute_json() {
  __batslib_json_check refute_json "$@"
}

# assert_json_output
# ==================
#
# Summary: Fail if captured output does not match every jq expression.
#
# Usage: assert_json_output [--slurp] <expression> [<expression> ...]
#
# Options and jq requirements are the same as for assert_json.
#
#   ```bash
#   run printf '%s\n' '{"name":"example"}'
#   assert_json_output '.name == "example"'
#   ```
#
# IO:
#   STDERR - the expression, JSON and jq output, on failure
# Globals:
#   output - READ
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including jq and usage errors
assert_json_output() {
  assert_json "${output?}" "$@"
}

# refute_json_output
# =================
#
# Summary: Fail if captured output matches any jq expression.
#
# Usage: refute_json_output [--slurp] <expression> [<expression> ...]
#
# Options and jq requirements are the same as for refute_json.
#
#   ```bash
#   run printf '%s\n' '{"name":"example"}'
#   refute_json_output '.name == "missing"'
#   ```
#
# IO:
#   STDERR - the expression, JSON and jq output, on failure
# Globals:
#   output - READ
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including jq and usage errors
refute_json_output() {
  refute_json "${output?}" "$@"
}

# Evaluate expressions in order and stop on the first failure.
# jq -e returns 1 for false/null and 4 for no result; other nonzero
# statuses are errors, never successful refutations.
__batslib_json_check() {
  local assertion="$1"
  shift
  if (( $# < 2 )); then
    printf '%s\n' 'expected JSON and at least one jq expression' \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi
  local json="$1" slurp='' expression result jq_status title
  shift
  if [[ "$1" == '--slurp' ]]; then
    slurp=1
    shift
  fi
  if (( $# == 0 )); then
    printf '%s\n' 'expected JSON and at least one jq expression' \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi
  if ! command -v jq >/dev/null 2>&1; then
    printf '%s\n' 'jq is required for JSON assertions; install jq and add it to PATH' \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi

  for expression in "$@"; do
    jq_status=0
    result=$(jq ${slurp:+--slurp} -e "$expression" <<< "$json" 2>&1) || jq_status=$?
    case "$jq_status" in
      0)
        [[ "$assertion" == assert_json ]] && continue
        title='json matches'
        ;;
      1|4)
        [[ "$assertion" == refute_json ]] && continue
        title='json does not match'
        ;;
      *) title="jq failed (exit status $jq_status)" ;;
    esac
    __batslib_print_data_failure "$title" json "$json" "$expression" "$result"
    return 1
  done
  return 0
}

# Print an expression failure using the original input's format as its label.
__batslib_print_data_failure() {
  batslib_print_kv_single_or_multi 10 \
    'expression' "$4" \
    "$2" "$3" \
    'output' "$5" \
    | batslib_decorate "$1" \
    | fail
}
