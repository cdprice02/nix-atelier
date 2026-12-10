# What this flake exports as its entry points (the flake-parts module,
# lib.mkConfigs, the consumer template) and the Configs it builds for itself
# to prove them: the home matrix (tier x gui x arch), one darwin and the
# NixOS pair, through mkConfigs.
{
  inputs,
  framework,
  ...
}:
let
  inherit (inputs.nixpkgs) lib;
  inherit (framework)
    systemsLib
    mkConfigsLib
    tiers
    userBase
    nixosHardwareStub
    ;

  withStateVersions = import ../tests/fixtures/mk-configs-with-state-versions.nix;

  homeConfigsAttrs = builtins.listToAttrs (
    lib.concatMap (
      tierName:
      lib.concatMap
        (
          withGui:
          map (arch: {
            name = systemsLib.mkHomeConfigName tierName withGui arch;
            value = {
              tier = tierName;
              inherit withGui;
              system = arch;
            };
          }) systemsLib.linuxSystems
        )
        [
          false
          true
        ]
    ) (builtins.attrNames tiers)
  );

  thisRepoConfigs = withStateVersions mkConfigsLib.mkConfigs {
    identity = {
      inherit (userBase)
        username
        name
        email
        github
        ;
    };
    configs = {
      home = homeConfigsAttrs;
      darwin."full-darwin".system = "aarch64-darwin";
      nixos = {
        "full-nixos" = {
          system = "x86_64-linux";
          hardwareModule = nixosHardwareStub;
        };
        "full-nixos-aarch64" = {
          system = "aarch64-linux";
          hardwareModule = nixosHardwareStub;
        };
      };
    };
  };
in
{
  flake = {
    flakeModules.default = inputs.flake-parts.lib.importApply ../lib/flake-module.nix {
      inherit framework;
    };

    lib = {
      inherit (mkConfigsLib) mkConfigs;
    };

    templates.default = {
      path = ../templates/default;
      description = "A flake-parts flake importing nix-atelier's flakeModules.default";
      welcomeText = ''
        Edit flake.nix: fill in your identity and at least one config, each with its stateVersion.
        Then `nix flake check`, and apply with `home-manager switch --flake .#<name>`
        (or `sudo darwin-rebuild switch --flake .#<name>` for a darwin config).
        See README.md for more.
      '';
    };

    inherit (thisRepoConfigs)
      homeConfigurations
      darwinConfigurations
      nixosConfigurations
      ;
  };
}
