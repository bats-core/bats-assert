# bats_require_yq
# ===============
#
# Summary: Declare the yq implementation used by YAML and TOML assertions.
#
# Usage: bats_require_yq <mikefarah|kislyuk>
#
# No implementation is selected automatically. Assertions check the program
# when called, so loading the library requires neither yq nor jq.
# BATSLIB_YQ and BATSLIB_TOMLQ name the programs to run instead of yq and
# tomlq on PATH, for when the declared implementation is not the one on PATH.
#
# IO:
#   STDERR - usage diagnostic, on failure
# Globals:
#   BATSLIB_YQ_IMPLEMENTATION - WRITE
#   BATSLIB_YQ, BATSLIB_TOMLQ - READ by the assertions; the yq and tomlq
#     programs to run, yq and tomlq on PATH when unset or empty
# Returns:
#   0 - if the declaration is valid
#   1 - otherwise
bats_require_yq() {
  BATSLIB_YQ_IMPLEMENTATION=''
  if (( $# == 1 )); then
    case "$1" in
      mikefarah|kislyuk) BATSLIB_YQ_IMPLEMENTATION="$1"; return 0 ;;
    esac
  fi
  printf '%s\n' 'expected bats_require_yq mikefarah or bats_require_yq kislyuk' \
    | batslib_decorate 'ERROR: bats_require_yq' | fail
  return 1
}

# assert_yaml
# ===========
#
# Summary: Fail if YAML does not match every expression.
#
# Usage: assert_yaml <yaml> [--slurp] <expression> [<expression> ...]
#
# Options:
#   <yaml>          The original YAML input to evaluate and show on failure.
#   --slurp         Use kislyuk's --slurp or mikefarah's eval-all.
#   <expression>    Passed unchanged to the declared implementation.
#
# Requires bats_require_yq mikefarah or bats_require_yq kislyuk first.
# Expressions use the declared program's matching semantics with -e.
# Missing programs and evaluation errors fail both assertion directions.
#
#   ```bash
#   bats_require_yq kislyuk
#   assert_yaml 'name: example' '.name == "example"'
#   ```
#
# IO:
#   STDERR - the expression, original YAML and program output, on failure
# Globals:
#   BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including usage and program errors
assert_yaml() {
  __batslib_yq_check assert_yaml yaml "$@"
}

# refute_yaml
# ===========
#
# Summary: Fail if YAML matches any expression.
#
# Usage: refute_yaml <yaml> [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for assert_yaml.
#
# IO:
#   STDERR - the expression, original YAML and program output, on failure
# Globals:
#   BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including usage and program errors
refute_yaml() {
  __batslib_yq_check refute_yaml yaml "$@"
}

# assert_yaml_output
# ==================
#
# Summary: Apply assert_yaml to captured output.
#
# Usage: assert_yaml_output [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for assert_yaml.
#
# IO:
#   STDERR - failure diagnostics as for assert_yaml
# Globals:
#   output, BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including usage and program errors
assert_yaml_output() {
  assert_yaml "${output?}" "$@"
}

# refute_yaml_output
# =================
#
# Summary: Apply refute_yaml to captured output.
#
# Usage: refute_yaml_output [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for refute_yaml.
#
# IO:
#   STDERR - failure diagnostics as for refute_yaml
# Globals:
#   output, BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including usage and program errors
refute_yaml_output() {
  refute_yaml "${output?}" "$@"
}

# Evaluate original input without mixing stderr warnings into results.
# Both implementations can return 1 for false/null and errors; kislyuk also
# uses 4 for no result. Retry these statuses without -e to distinguish
# nonmatches from errors without parsing diagnostics.
# The subshell keeps the temporary-file cleanup trap local to this call.
__batslib_yq_check() (
  local assertion="$1" format="$2"
  shift 2
  local format_label=YAML
  [[ "$format" == toml ]] && format_label=TOML
  local input="${1-}" slurp='' expression result eval_status nonmatch title program
  if (( $# < 2 )); then
    printf 'expected %s and at least one yq expression\n' "$format_label" \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi
  shift
  if [[ "$1" == --slurp ]]; then
    slurp=1
    shift
  fi
  if (( $# == 0 )); then
    printf 'expected %s and at least one yq expression\n' "$format_label" \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi
  program=$(__batslib_yq_program "$assertion" "$format") || return 1

  local -a arguments=()
  if [[ "$BATSLIB_YQ_IMPLEMENTATION" == mikefarah ]]; then
    arguments=(eval)
    [[ -n "$slurp" ]] && arguments=(eval-all)
    arguments+=("--input-format=$format" --output-format=yaml --no-colors --expression)
  else
    arguments=(-M)
    [[ -n "$slurp" ]] && arguments+=(--slurp)
  fi

  local temporary
  temporary=$(mktemp -d) || return 1
  trap 'rm -rf "$temporary"' EXIT
  for expression in "$@"; do
    eval_status=0 nonmatch=''
    result=$("$program" -e "${arguments[@]}" "$expression" <<< "$input" 2>"$temporary/stderr") || eval_status=$?
    if (( eval_status == 1 || eval_status == 4 )); then
      if "$program" "${arguments[@]}" "$expression" <<< "$input" > /dev/null 2>"$temporary/stderr"; then
        eval_status=0 nonmatch=1
      fi
    fi
    case "$eval_status:$nonmatch" in
      0:)
        [[ "$assertion" == assert_* ]] && continue
        title="$format matches"
        ;;
      0:1)
        [[ "$assertion" == refute_* ]] && continue
        title="$format does not match"
        ;;
      *)
        title="$program failed (exit status $eval_status)"
        result="$(<"$temporary/stderr")"
        ;;
    esac
    __batslib_print_data_failure "$title" "$format" "$input" "$expression" "$result"
    return 1
  done
  return 0
)

# Return the declared format reader on stdout, or an actionable diagnostic.
__batslib_yq_program() {
  local assertion="$1" format="$2" version program="${BATSLIB_YQ:-yq}"
  case "${BATSLIB_YQ_IMPLEMENTATION-}" in
    mikefarah|kislyuk) ;;
    *)
      printf '%s\n' 'declare yq with bats_require_yq mikefarah or bats_require_yq kislyuk before using YAML or TOML assertions' \
        | batslib_decorate "ERROR: $assertion" | fail
      return 1
      ;;
  esac
  if ! version=$("$program" --version 2>/dev/null); then
    printf '%s yq is required; install it and add yq to PATH, or set BATSLIB_YQ to the program\n' "$BATSLIB_YQ_IMPLEMENTATION" \
      | batslib_decorate "ERROR: $assertion" | fail
    return 1
  fi
  case "$BATSLIB_YQ_IMPLEMENTATION:$version" in
    mikefarah:*github.com/mikefarah/yq/*|kislyuk:'yq '[0-9]*) ;;
    *)
      printf '%s does not match the declaration; install the declared implementation or change bats_require_yq\n' "$program" \
        | batslib_decorate "ERROR: $assertion" | fail
      return 1
      ;;
  esac

  if [[ "$BATSLIB_YQ_IMPLEMENTATION" == kislyuk && "$format" == toml ]]; then
    program="${BATSLIB_TOMLQ:-tomlq}"
    if ! version=$("$program" --version 2>/dev/null) || [[ "$version" != 'tomlq '[0-9]* ]]; then
      printf '%s\n' 'kislyuk tomlq is required for TOML assertions; install kislyuk yq and add tomlq to PATH, or set BATSLIB_TOMLQ to the program' \
        | batslib_decorate "ERROR: $assertion" | fail
      return 1
    fi
  fi
  printf '%s\n' "$program"
}
