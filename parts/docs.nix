# The generated docs: the packages `just docs` copies over docs/*.md, and the
# drift check that fails when the committed copies are stale.
{
  self,
  inputs,
  framework,
  ...
}:
let
  inherit (inputs.nixpkgs) lib;
  inherit (framework) pkgsFor systemsLib installedPackageNames;
  toolCatalog = import ../modules/tool-catalog.nix;

  docsCatalogValid = import ../lib/tool-catalog-drift.nix {
    inherit lib toolCatalog installedPackageNames;
  };

  docsGenerated =
    (import ../modules/docs-gen.nix {
      inherit lib;
      inherit (systemsLib) mkHomeConfigName;
      linuxArches = systemsLib.linuxSystems;
    })
      {
        inherit toolCatalog;
        inherit (framework) tiers;
        darwinConfigNames = builtins.attrNames self.darwinConfigurations;
      };
in
{
  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
    in
    {
      # writeText needs a builder matching the system, so these cover every
      # system and `just docs` builds natively wherever it runs.
      packages = {
        docs-profiles-md = pkgs.writeText "profiles.md" docsGenerated.profilesMd;
        docs-tools-md = pkgs.writeText "tools.md" docsGenerated.toolsMd;
      };

      checks.docs-drift =
        assert docsCatalogValid;
        pkgs.runCommand "check-docs-drift" { } ''
          if ! diff -u ${../docs/profiles.md} ${pkgs.writeText "profiles.md" docsGenerated.profilesMd}; then
            echo "docs/profiles.md is out of date: run 'just docs' and commit the result"
            exit 1
          fi
          if ! diff -u ${../docs/tools.md} ${pkgs.writeText "tools.md" docsGenerated.toolsMd}; then
            echo "docs/tools.md is out of date: run 'just docs' and commit the result"
            exit 1
          fi
          touch $out
        '';
    };
}
