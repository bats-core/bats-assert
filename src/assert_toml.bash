# assert_toml
# ===========
#
# Summary: Fail if TOML does not match every expression.
#
# Usage: assert_toml <toml> [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for assert_yaml.
# Uses mikefarah yq with TOML input, or kislyuk's tomlq on original input.
#
#   ```bash
#   bats_require_yq mikefarah
#   assert_toml 'name = "example"' '.name == "example"'
#   ```
#
# IO:
#   STDERR - the expression, original TOML and program output, on failure
# Globals:
#   BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including usage and program errors
assert_toml() {
  __batslib_yq_check assert_toml toml "$@"
}

# refute_toml
# ===========
#
# Summary: Fail if TOML matches any expression.
#
# Usage: refute_toml <toml> [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for assert_yaml.
#
# IO:
#   STDERR - the expression, original TOML and program output, on failure
# Globals:
#   BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including usage and program errors
refute_toml() {
  __batslib_yq_check refute_toml toml "$@"
}

# assert_toml_output
# ==================
#
# Summary: Apply assert_toml to captured output.
#
# Usage: assert_toml_output [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for assert_toml.
#
# IO:
#   STDERR - failure diagnostics as for assert_toml
# Globals:
#   output, BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if every expression matches
#   1 - otherwise, including usage and program errors
assert_toml_output() {
  assert_toml "${output?}" "$@"
}

# refute_toml_output
# =================
#
# Summary: Apply refute_toml to captured output.
#
# Usage: refute_toml_output [--slurp] <expression> [<expression> ...]
#
# Options and declaration requirements are the same as for refute_toml.
#
# IO:
#   STDERR - failure diagnostics as for refute_toml
# Globals:
#   output, BATSLIB_YQ_IMPLEMENTATION - READ
# Returns:
#   0 - if no expression matches
#   1 - otherwise, including usage and program errors
refute_toml_output() {
  refute_toml "${output?}" "$@"
}
