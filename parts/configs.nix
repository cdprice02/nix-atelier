# What this flake exports as its entry points (the flake-parts module,
# lib.mkConfigs, the consumer template) and the Configs it builds for itself
# to prove them: the home matrix (tier x gui x arch), one darwin and the
# NixOS pair, declared through the flake-parts module a consumer imports.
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

  flakeModule = inputs.flake-parts.lib.importApply ../lib/flake-module.nix { inherit framework; };

  homeConfigsAttrs = builtins.listToAttrs (
    lib.concatMap (
      tierName:
      lib.concatMap
        (
          withGui:
          map (arch: {
            name = systemsLib.mkHomeConfigName tierName withGui arch;
            value = {
              system = arch;
              gui.enable = withGui;
              modules = [ { atelier.tier = tierName; } ];
            };
          }) systemsLib.linuxSystems
        )
        [
          false
          true
        ]
    ) (builtins.attrNames tiers)
  );
in
{
  imports = [ flakeModule ];

  atelier = {
    sharedModules = [ ../tests/fixtures/state-version-home.nix ];
    sharedSystemModules = [ ../tests/fixtures/state-version-system.nix ];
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
          gui.enable = true;
          hardwareModule = nixosHardwareStub;
        };
        "full-nixos-aarch64" = {
          system = "aarch64-linux";
          gui.enable = true;
          hardwareModule = nixosHardwareStub;
        };
      };
    };
  };

  flake = {
    flakeModules.default = flakeModule;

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
  };
}
