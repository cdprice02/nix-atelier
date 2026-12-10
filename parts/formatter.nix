# `nix fmt`, the pre-commit hook and the dev shell, all from one treefmt
# evaluation so editor, hook and CI agree.
{ framework, ... }:
let
  inherit (framework) pkgsFor treefmtEval preCommitFor;
in
{
  perSystem =
    { system, ... }:
    let
      hooks = preCommitFor system true;
    in
    {
      formatter = treefmtEval.${system}.config.build.wrapper;

      # The tools come from this flake's nixpkgs, so there is no separately
      # pinned version to drift.
      devShells.default = (pkgsFor system).mkShell {
        inherit (hooks) shellHook;
        packages = [ treefmtEval.${system}.config.build.wrapper ] ++ hooks.enabledPackages;
      };
    };
}
