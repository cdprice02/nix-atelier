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

  thisRepoConfigs = mkConfigsLib.mkConfigs {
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
      description = "A minimal flake.nix calling nix-atelier's lib.mkConfigs";
      welcomeText = ''
        Edit flake.nix: fill in your identity and at least one config.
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
