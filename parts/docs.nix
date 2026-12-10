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
  inherit (framework) pkgsFor systemsLib installedPackages;

  docsReference = import ../lib/docs-reference.nix { inherit lib; };

  # The flake-parts module's own options, evaluated the way a consumer's
  # flake sees them.
  flakeModuleOptions =
    (inputs.flake-parts.lib.evalFlakeModule { inherit inputs; } {
      imports = [ self.flakeModules.default ];
      systems = [ "x86_64-linux" ];
    }).options;

  docsGenerated =
    (import ../modules/docs-gen.nix {
      inherit lib;
      inherit (systemsLib) mkHomeConfigName;
      linuxArches = systemsLib.linuxSystems;
    })
      {
        inherit (framework) tiers;
        darwinConfigNames = builtins.attrNames self.darwinConfigurations;
      };

  optionsMd = docsReference.optionsMd [
    {
      title = "Flake module";
      intro = "Set in the consumer's flake through `flakeModules.default`.";
      options = flakeModuleOptions;
    }
    {
      title = "Home Manager";
      intro = "Set per Config in `atelier.sharedModules` or a Config's `modules`. Read from the broadest Config, so every feature's options appear.";
      options = self.homeConfigurations.full-gui.options;
    }
  ];

  toolsMd = docsReference.toolsMd {
    packages = installedPackages;
    why = import ../lib/tool-why.nix;
  };

  generated = {
    "profiles.md" = docsGenerated.profilesMd;
    "options.md" = optionsMd;
    "tools.md" = toolsMd;
  };
in
{
  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
      files = lib.mapAttrs pkgs.writeText generated;
    in
    {
      # writeText needs a builder matching the system, so these cover every
      # system and `just docs` builds natively wherever it runs.
      packages = {
        docs-profiles-md = files."profiles.md";
        docs-options-md = files."options.md";
        docs-tools-md = files."tools.md";
      };

      checks.docs-drift = pkgs.runCommand "check-docs-drift" { } ''
        ${lib.concatStrings (
          lib.mapAttrsToList (name: file: ''
            if ! diff -u ${../docs + "/${name}"} ${file}; then
              echo "docs/${name} is out of date: run 'just docs' and commit the result"
              exit 1
            fi
          '') files
        )}
        touch $out
      '';
    };
}
