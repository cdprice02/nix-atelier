# Nix has one formatter owner: the treefmt wrapper. `nix fmt`, the dev shell
# and the pre-commit hook must run that exact wrapper, and no other hook may
# format or lint Nix on its own, or a file `nix fmt` writes can be rejected at
# commit time.
{
  lib,
  mkEvalCheck,
  formatter,
  preCommitFor,
  system,
  ...
}:
let
  # The hook set is data, so the same predicates judge the real hooks and a
  # planted divergent set.
  hookCfg = hooks: hooks.config.hooks;
  treefmtRuns =
    hooks:
    let
      inherit ((hookCfg hooks)) treefmt;
    in
    treefmt.enable && lib.hasPrefix "${formatter}/bin/treefmt " treefmt.entry;
  rivals =
    hooks:
    lib.attrNames (
      lib.filterAttrs (name: hook: name != "treefmt" && hook.enable && lib.hasInfix "nix" hook.files) (
        hookCfg hooks
      )
    );

  real = preCommitFor system false;
  divergent = real.config.hooks // {
    nixfmt = real.config.hooks.nixfmt // {
      enable = true;
    };
  };
in
{
  nix-formatter-owner = mkEvalCheck "nix-formatter-owner" {
    "the hook runs the treefmt wrapper that nix fmt runs" = treefmtRuns real;
    "no other hook formats or lints Nix" = rivals real == [ ];
    "a second Nix hook is reported" =
      builtins.length (rivals {
        config.hooks = divergent;
      }) == 1;
  };
}
