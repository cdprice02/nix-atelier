# Framework-level, always-on (like the core modules and env.nix): the facts
# that belong to this machine rather than to any one feature. nativeInstallers
# lives here rather than in claude.nix so excluding the claude feature does
# not disable the mechanism for someone using it for something unrelated to
# Claude. Feature-owned options live under atelier.features.<name>.
#
# mkConfigs callers set these through a config's own extraConfig.
{
  config,
  lib,
  pkgs,
  user,
  atelierLib,
  ...
}:
let
  inherit (atelierLib) failures doctorChecks;
  mkNativeInstaller = import ./lib/native-installer.nix { inherit pkgs user failures; };

  # Keyed by binary name so two entries can't collide silently.
  nativeInstallerMods = lib.listToAttrs (
    map (spec: {
      name = "nativeInstaller-${spec.binary}";
      value = lib.hm.dag.entryAfter spec.after (mkNativeInstaller {
        inherit (spec) binary url sha256;
      });
    }) config.atelier.nativeInstallers
  );

  installerAliases = lib.foldl' (acc: spec: acc // spec.aliases) { } config.atelier.nativeInstallers;
in
{
  options.atelier = {
    nativeInstallers = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            binary = lib.mkOption {
              type = lib.types.str;
              description = "Name of the installed binary. The installer is skipped when ~/.local/bin/<binary> exists, and the doctor checks that path.";
            };
            url = lib.mkOption {
              type = lib.types.str;
              description = "URL of the vendor install script.";
            };
            sha256 = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Hex sha256 of the install script. When set, the script is downloaded to a file, verified, and only then run; a mismatch records an activation failure and nothing runs. When null the script is piped into bash unverified, as for vendors whose installer URL is not versioned.";
            };
            after = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ "writeBoundary" ];
              description = "Home Manager activation steps this installer runs after.";
            };
            aliases = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = { };
              example = {
                mytool = "mytool --flag";
              };
              description = "Shell aliases (zsh and bash) installed with this tool, name to command.";
            };
          };
        }
      );
      default = [ ];
      description = "Extra native-installer CLIs (vendor curl-piped install scripts), for tools that aren't in nixpkgs or update too fast for Nix's rebuild cycle to track. The framework has no opinion on what these are.";
    };
  };

  config = {
    home.activation = nativeInstallerMods // {
      # Ordered after every other step by naming them all, so a step added
      # anywhere is covered without a list to keep in sync here.
      atelierFailureReport = lib.hm.dag.entryAfter (lib.attrNames (
        lib.removeAttrs config.home.activation [ "atelierFailureReport" ]
      )) failures.report;
    };

    atelier.doctor.checks.native-installers = lib.mkIf (config.atelier.nativeInstallers != [ ]) (
      doctorChecks.binaries (
        map (spec: {
          inherit (spec) binary;
          path = "${config.home.homeDirectory}/.local/bin/${spec.binary}";
        }) config.atelier.nativeInstallers
      )
    );

    programs.zsh.shellAliases = installerAliases;
    programs.bash.shellAliases = installerAliases;
  };
}
