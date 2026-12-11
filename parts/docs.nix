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

  docsReference = import ./docs/reference.nix { inherit lib; };

  # The flake-parts module's own options, evaluated the way a consumer's
  # flake sees them.
  flakeModuleOptions =
    (inputs.flake-parts.lib.evalFlakeModule { inherit inputs; } {
      imports = [ self.flakeModules.default ];
      systems = [ "x86_64-linux" ];
    }).options;

  docsGenerated =
    (import ./docs/configs.nix {
      inherit lib;
      inherit (systemsLib) mkHomeConfigName;
      linuxArches = systemsLib.linuxSystems;
      allArches = systemsLib.allSystems;
    })
      {
        inherit (framework) tiers declarations;
        darwinConfigs = lib.mapAttrsToList (
          name: cfg:
          let
            hm = cfg._module.args.hmConfig.atelier;
          in
          {
            inherit name;
            inherit (hm) tier;
            gui = hm.gui.enable;
            system = cfg.pkgs.stdenv.hostPlatform.system;
          }
        ) self.darwinConfigurations;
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
    sections = import ./docs/tool-sections.nix {
      inherit lib;
      inherit (framework.builders) mkHomeConfig;
      inherit (framework) user declarations;
      systems = systemsLib.allSystems;
      extraModules = [ ../tests/fixtures/state-version-home.nix ];
    };
    installed = installedPackages;
    why = import ./docs/tool-why.nix;
  };

  generated = {
    "configs.md" = docsGenerated.configsMd;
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
      # Not `packages`: `nix flake check` evaluates every package on every
      # system, and these results are the same everywhere. The lint job builds
      # the drift check once; `just docs` builds the files natively wherever
      # it runs, so each system has its own writeText.
      legacyPackages = {
        docs-configs-md = files."configs.md";
        docs-options-md = files."options.md";
        docs-tools-md = files."tools.md";

        docs-drift = pkgs.runCommand "docs-drift" { } ''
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
    };
}
