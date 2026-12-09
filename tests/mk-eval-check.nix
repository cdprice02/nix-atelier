# Turns named boolean conditions into a check. Every condition is evaluated,
# so one failure never hides another, and a failing check is a build failure
# whose log names each false (or throwing) condition. A passing check is an
# empty derivation.
{ pkgs }:
name: conditions:
assert conditions != { } || throw "mkEvalCheck ${name}: no conditions";
let
  inherit (pkgs) lib;
  verdict =
    condition:
    let
      result = builtins.tryEval conditions.${condition};
    in
    if !result.success then
      "threw during evaluation"
    else if result.value != true then
      "false"
    else
      null;
  failing = lib.filter (condition: verdict condition != null) (builtins.attrNames conditions);
  report = lib.concatMapStrings (condition: "  - ${condition} (${verdict condition})\n") failing;
in
if failing == [ ] then
  pkgs.runCommand "check-${name}" { } "touch $out"
else
  pkgs.runCommand "check-${name}" { } ''
    printf '%s' ${lib.escapeShellArg "check ${name}: ${toString (builtins.length failing)} failing condition(s):\n${report}"} >&2
    exit 1
  ''
