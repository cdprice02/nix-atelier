# Builds one Config of each kind (standalone Home Manager, nix-darwin, NixOS)
# from a resolved identity and the Config's own modules. The flake-parts
# module is the only caller; it owns the schema and the identity merge.
#
# `lib`, `systems`, the sops and caret modules, the darwin-only modules and
# the feature input modules are injected because only the flake that holds
# the inputs can supply them.
{
  lib,
  systems,
  sopsNixModule,
  caretModule,
  nixHomebrewModule,
  featureInputModules ? { },
  # Default source of each atelier.dotfiles entry, by name: the framework's
  # pinned non-flake inputs.
  dotfileInputs ? { },
}:
let
  inherit (systems)
    pkgsConfig
    pkgsFor
    pairOk
    hmLib
    hmDarwinModule
    darwinLib
    nixosHmModule
    isLinux
    ;

  featuresLib = import ./features.nix { inherit lib; };
  inherit (featuresLib) declarations tiers;

  # The SSH key file name is the email's local part.
  mkUser = base: base // { sshKey = builtins.elemAt (builtins.split "@" base.email) 0; };

  # The module list every Config starts from: core modules, every feature
  # declaration (each gated by its own enable), and the GUI module for the
  # system. `gui` only sets the default of `atelier.gui.enable`.
  baseModules =
    { gui, system }:
    [
      ../modules/atelier-lib.nix
      ../modules/atelier.nix
      { _module.args.tierNames = builtins.attrNames tiers; }
      { atelier.gui.enable = lib.mkDefault gui; }
      ../modules/core/home.nix
      ../modules/core/shell.nix
      ../modules/core/ssh.nix
      ../modules/core/git.nix
      ../modules/core/packages.nix
      ../modules/core/editor.nix
      ../modules/core/activation.nix
      ../modules/env.nix
      ../modules/native-installers.nix
      ../modules/doctor.nix
      ../modules/dotfiles.nix
      { _module.args.dotfileInputs = dotfileInputs; }
      sopsNixModule
      caretModule
    ]
    ++ lib.concatMap (n: [ declarations.${n}.module ] ++ (featureInputModules.${n} or [ ])) (
      builtins.attrNames declarations
    )
    ++ lib.optional gui (
      if isLinux system then ../modules/gui-linux.nix else ../modules/gui-darwin.nix
    );

  mkHomeConfig =
    {
      system,
      user,
      gui,
      modules,
    }:
    assert pairOk;
    hmLib.homeManagerConfiguration {
      pkgs = pkgsFor system;
      extraSpecialArgs = {
        inherit user;
      };
      modules = baseModules { inherit system gui; } ++ modules ++ [ { nixpkgs.config = pkgsConfig; } ];
    };

  mkDarwinConfig =
    {
      system,
      user,
      gui,
      modules,
      systemModules,
    }:
    assert pairOk;
    darwinLib.lib.darwinSystem {
      inherit system;
      specialArgs = {
        inherit user;
      };
      modules = [
        ../modules/atelier-lib.nix
        ../system/home-manager.nix
        ../system/darwin.nix
        ../system/darwin-browser.nix
        nixHomebrewModule
      ]
      ++ featuresLib.systemModules "darwin"
      ++ systemModules
      ++ [
        hmDarwinModule
        {
          nixpkgs.pkgs = pkgsFor system;
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = false;
            backupFileExtension = "bk";
            extraSpecialArgs = {
              inherit user;
            };
            # Real `.app` bundles with their own icons, whatever the
            # stateVersion: Home Manager's default below 25.11 is a symlinked
            # apps directory, which Spotlight and the Dock handle poorly.
            sharedModules = [
              {
                targets.darwin.copyApps.enable = lib.mkDefault true;
                targets.darwin.linkApps.enable = lib.mkDefault false;
              }
            ];
            users.${user.username}.imports = baseModules { inherit system gui; } ++ modules;
          };
        }
      ];
    };

  mkNixosConfig =
    {
      system,
      user,
      gui,
      modules,
      systemModules,
      hardwareModule,
    }:
    lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit user;
      };
      modules = [
        ../modules/atelier-lib.nix
        ../system/home-manager.nix
        ../system/nixos.nix
        hardwareModule
      ]
      ++ featuresLib.systemModules "nixos"
      ++ systemModules
      ++ [
        nixosHmModule
        {
          # useGlobalPkgs means Home Manager uses NixOS's own pkgs, not a
          # separately-instantiated one; so that pkgs needs the same
          # config (allowUnfree) pkgsFor already applies for home/darwin,
          # set here the NixOS way (nixpkgs.pkgs). Only an actual build
          # catches a miss: eval-only checks never force this option.
          nixpkgs.pkgs = pkgsFor system;
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            extraSpecialArgs = {
              inherit user;
            };
            users.${user.username}.imports = baseModules { inherit system gui; } ++ modules;
          };
        }
      ];
    };
in
{
  inherit
    mkUser
    mkHomeConfig
    mkDarwinConfig
    mkNixosConfig
    tiers
    ;
  inherit (featuresLib) declarations mkFeature;
}
