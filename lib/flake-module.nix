# The flake-parts module consumers import: `atelier.identity` and
# `atelier.configs.{home,darwin,nixos}.<name>` become the flake's
# homeConfigurations, darwinConfigurations and nixosConfigurations. Applied to
# this flake's framework bindings by flake-parts' importApply, so a consumer
# needs none of this flake's inputs.
{ framework }:
{ lib, config, ... }:
let
  inherit (framework)
    mkConfigsLib
    systemsLib
    ;
  inherit (lib) mkOption types;
  cfg = config.atelier;

  # Every identity field is nullable so a Config can override just one of
  # them; a field still unset once the two levels are merged is an error.
  identityOptions = {
    username = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Unix username; also the Home Manager users.<username> key on darwin and NixOS.";
    };
    name = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Full name, used for the git commit identity.";
    };
    email = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Email address; its local part names the SSH key and it builds the GitHub noreply commit email.";
    };
    github = {
      user = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "GitHub username.";
      };
      id = mkOption {
        type = types.nullOr types.int;
        default = null;
        description = "GitHub numeric user id; without it, commits use the lower-privacy noreply form.";
      };
    };
  };

  identityType = types.submodule { options = identityOptions; };

  resolveIdentity =
    where: override:
    let
      pick =
        field:
        let
          value = if override.${field} != null then override.${field} else cfg.identity.${field};
        in
        if value == null then
          throw "${where}: identity.${field} is not set: set atelier.identity.${field}, or identity.${field} on this Config"
        else
          value;
      pickGithub =
        field:
        if override.github.${field} != null then override.github.${field} else cfg.identity.github.${field};
      githubUser = pickGithub "user";
    in
    mkConfigsLib.mkUser {
      username = pick "username";
      name = pick "name";
      email = pick "email";
      github = {
        user =
          if githubUser == null then
            throw "${where}: identity.github.user is not set: set atelier.identity.github.user, or identity.github.user on this Config"
          else
            githubUser;
        id = pickGithub "id";
      };
    };

  # Options every Config kind carries.
  commonOptions = {
    identity = mkOption {
      type = identityType;
      default = { };
      description = "Fields of atelier.identity to override for this Config only; unset fields keep the flake-level value.";
    };
    modules = mkOption {
      type = types.listOf types.deferredModule;
      default = [ ];
      description = "Home Manager modules for this Config, after atelier.sharedModules. Set `atelier.*` options here: features, `atelier.tier`, dotfiles.";
    };
  };

  systemOptions = {
    systemModules = mkOption {
      type = types.listOf types.deferredModule;
      default = [ ];
      description = "nix-darwin or NixOS system modules for this Config, after atelier.sharedSystemModules.";
    };
  };

  guiOption = default: {
    gui.enable = mkOption {
      type = types.bool;
      inherit default;
      description = "Whether this Config has a desktop: selects the platform GUI module and sets `atelier.gui.enable` for Home Manager.";
    };
  };

  systemOption =
    systems:
    mkOption {
      type = types.enum systems;
      description = "The platform this Config builds for.";
    };

  kindOption =
    description: options:
    mkOption {
      inherit description;
      default = { };
      type = types.attrsOf (types.submodule { inherit options; });
    };

  # Features, tier and dotfiles are Home Manager options set through
  # `modules`, so the profile compositor gets no feature lists of its own.
  userData = { };
in
{
  options.atelier = {
    identity = mkOption {
      type = identityType;
      default = { };
      description = "Who you are, shared by every Config: threaded into every module as the `user` argument. A Config can override single fields with its own `identity`.";
    };

    sharedModules = mkOption {
      type = types.listOf types.deferredModule;
      default = [ ];
      description = "Home Manager modules added to every Config of every kind, before the Config's own `modules`.";
    };

    sharedSystemModules = mkOption {
      type = types.listOf types.deferredModule;
      default = [ ];
      description = "System modules added to every darwin and NixOS Config, before the Config's own `systemModules`.";
    };

    configs = {
      home = kindOption "Standalone Home Manager Configs, for any supported system." (
        commonOptions
        // guiOption false
        // {
          system = systemOption systemsLib.allSystems;
        }
      );
      darwin = kindOption "nix-darwin plus Home Manager Configs." (
        commonOptions
        // systemOptions
        // guiOption true
        // {
          system = systemOption systemsLib.darwinSystems;
        }
      );
      nixos = kindOption "NixOS plus Home Manager Configs." (
        commonOptions
        // systemOptions
        // guiOption false
        // {
          system = systemOption systemsLib.linuxSystems;
          hardwareModule = mkOption {
            type = types.deferredModule;
            description = "The machine's hardware-configuration.nix.";
          };
        }
      );
    };
  };

  config.flake = {
    homeConfigurations = lib.mkIf (cfg.configs.home != { }) (
      lib.mapAttrs (
        name: entry:
        mkConfigsLib.mkHomeConfig {
          inherit (entry) system;
          inherit userData;
          tier = "full";
          withGui = entry.gui.enable;
          user = resolveIdentity "atelier.configs.home.${name}" entry.identity;
          modules = cfg.sharedModules ++ entry.modules;
        }
      ) cfg.configs.home
    );

    darwinConfigurations = lib.mkIf (cfg.configs.darwin != { }) (
      lib.mapAttrs (
        name: entry:
        mkConfigsLib.mkDarwinConfig {
          inherit (entry) system;
          inherit userData;
          withGui = entry.gui.enable;
          user = resolveIdentity "atelier.configs.darwin.${name}" entry.identity;
          modules = cfg.sharedModules ++ entry.modules;
          systemModules = cfg.sharedSystemModules ++ entry.systemModules;
        }
      ) cfg.configs.darwin
    );

    nixosConfigurations = lib.mkIf (cfg.configs.nixos != { }) (
      lib.mapAttrs (
        name: entry:
        mkConfigsLib.mkNixosConfig {
          inherit (entry) system hardwareModule;
          inherit userData;
          withGui = entry.gui.enable;
          user = resolveIdentity "atelier.configs.nixos.${name}" entry.identity;
          modules = cfg.sharedModules ++ entry.modules;
          systemModules = cfg.sharedSystemModules ++ entry.systemModules;
        }
      ) cfg.configs.nixos
    );
  };
}
