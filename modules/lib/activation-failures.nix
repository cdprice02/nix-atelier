# Shared failure recording for activation steps. A step that cannot finish
# records itself instead of aborting: every other step still runs and every
# link is still made, and one report at the very end fails the switch and
# names each recorded step. Without it a broken machine looks healthy,
# because a warning does not change the exit status.
#
# Both halves are plain shell, so they work in Home Manager's activation
# script and in a nix-darwin activation script alike. Each script is one
# shell, which is why a plain variable carries the failures between steps.
# `step` and `detail` are shell words spliced into a double-quoted string, so
# a step may refer to its own loop variables ("toolchain install $_tc").
{
  # Shell that records one failed step. Never exits, so a step uses it as the
  # tail of `cmd || <record>` or in the failure branch of an `if`.
  record =
    {
      step,
      detail ? "",
    }:
    ''
      _atelier_failures="''${_atelier_failures:-}  - ${step}${
        if detail == "" then "" else ": ${detail}"
      }"$'\n'
      echo "warning: ${step} failed; the switch will report it at the end" >&2
    '';

  # Shell that must run after every step: lists the recorded steps and fails
  # the script, or does nothing when none were recorded.
  report = ''
    if [ -n "''${_atelier_failures:-}" ]; then
      echo >&2
      echo "The switch finished, but these steps failed:" >&2
      printf '%s' "$_atelier_failures" >&2
      echo "Fix the cause, then switch again." >&2
      exit 1
    fi
  '';
}
