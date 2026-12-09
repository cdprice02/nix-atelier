# Framework-level, always-on (like the core modules and env.nix): machine-specific
# integration that isn't tied to any one feature. Previously
# nativeInstallers/configRepos lived entirely inside claude.nix, the first
# and only consumer, which meant excludeFeatures = ["claude"] silently
# disabled both mechanisms for anyone using them for something unrelated to
# Claude. atelier.aws.profile and atelier.sops.* move here too, for the same
# reason: they're machine-level settings, not feature-gated ones (cloud.nix
# and secrets-sops.nix only consume them, they don't own them).
#
# mkConfigs callers set these through a config's own extraConfig; this
# repo's own placeholder identity sets them (all defaults) through the
# bridge module in flake.nix's mkProfile (translating userData's flat
# aws/nativeInstallers/configRepos/sops fields into these options via
# lib.mkDefault, so a real extraConfig definition elsewhere always wins
# without conflicting).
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

  # Real, independently-pushed git clones of private config repos, keyed by
  # the path under $HOME to clone into. Not submodules of this (public) repo:
  # a private submodule would break every CI job's `submodules: recursive`
  # checkout (no credentials for a private repo there), and the URL would
  # otherwise have to live in this public repo's .gitmodules. Guarded like
  # the SSH-key activation hook in core/ssh.nix: write-once, never re-clones over
  # local changes. A failed clone is recorded rather than aborting: on a fresh
  # machine the SSH key is often not on GitHub yet, and nothing later in
  # activation depends on the clone. BatchMode makes a missing key or host
  # key fail at once instead of waiting on a prompt nobody can answer.
  configRepoMods = lib.mapAttrs' (
    path: url:
    lib.nameValuePair "configRepo-${path}" (
      lib.hm.dag.entryAfter [ "writeBoundary" "githubKnownHost" ] ''
        if [ ! -d "$HOME/${path}/.git" ]; then
          GIT_SSH_COMMAND="${pkgs.openssh}/bin/ssh -o BatchMode=yes" \
            $DRY_RUN_CMD ${pkgs.git}/bin/git clone "${url}" "$HOME/${path}" \
            || ${
              failures.record {
                step = "configRepo ${path} clone";
                detail = "ensure your SSH key is added to GitHub, then switch again";
              }
            }
        fi
      ''
    )
  ) config.atelier.configRepos;

  installerAliases = lib.foldl' (acc: spec: acc // spec.aliases) { } config.atelier.nativeInstallers;
in
{
  options.atelier = {
    aws.profile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Default AWS_PROFILE for this machine. Left unset by default: a hardcoded default risks a command silently hitting the wrong account.";
    };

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

    configRepos = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Private config repos to clone, keyed by the path under $HOME to clone into.";
    };

    sops = {
      file = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Absolute path to a real secrets.yaml. Presence is the on/off switch for sops-nix; unset means the manual ~/.config/secrets/env path, which stays fully supported.";
      };
      secrets = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule (
            { name, ... }:
            {
              options = {
                mode = lib.mkOption {
                  type = lib.types.enum [
                    "file"
                    "export"
                  ];
                  default = "file";
                  description = "Where the secret is available. `file`: decrypted to a file of its own (see `path`) for whatever needs it to read; the value is never in a shell environment, so child processes, tmux panes and agents do not inherit it. `export`: also exported as an environment variable from ~/.config/secrets/env in every shell, for a tool that insists on finding it in its environment. ~/.config/secrets/env is rendered whenever atelier.sops.file is set, and holds only the `export` secrets.";
                };
                path = lib.mkOption {
                  type = lib.types.str;
                  readOnly = true;
                  description = "Path of the decrypted file, whatever the mode.";
                };
              };
              config.path = config.sops.secrets.${name}.path;
            }
          )
        );
        default = { };
        example = {
          GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
          SERVICE_TOKEN = { };
        };
        description = "Secrets to decrypt from atelier.sops.file, keyed by their name in that file. Only meaningful when file is set.";
      };
      userSystemd = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether this Linux host runs a user systemd manager sops-nix can drive. Set false where it can't (nix-user-chroot, containers): activation then runs sops-nix's install script directly, skips Home Manager's systemd steps, and keeps decrypted secrets under $XDG_STATE_HOME instead of $XDG_RUNTIME_DIR. No effect on darwin.";
      };
    };

    tmux.sshSessions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "denali" ];
      description = "ssh host aliases tmux-sessionizer offers as sessions. Each opens a session of that name running `ssh <host>`, falling back to a local shell when ssh exits; new windows and splits in it run the same command. The hosts also get ssh connection multiplexing. The aliases themselves are resolved by ~/.ssh/config, not defined here.";
    };

    submodules = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Private remote overrides for config/ submodules, keyed by submodule name. See core/ssh.nix's submoduleOverrides activation script.";
    };

    rust = {
      toolchains = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "stable" ];
        example = [
          "stable"
          "beta"
          "nightly"
        ];
        description = "rustup toolchains lang-rust installs at activation when missing. Never updated on switch: `rustup update` does that. A project's `rust-toolchain.toml` still wins inside that project.";
      };
      defaultToolchain = lib.mkOption {
        type = lib.types.str;
        default = "stable";
        description = "Toolchain `rustup default` points at, used outside any project that pins its own. Must be one of atelier.rust.toolchains.";
      };
    };

    checkoutPath = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/.nix-atelier";
      description = "Absolute path to a local checkout of this framework's own repo, if one exists. Backs the claude/nvim symlink targets, the gitalias git include, and the submoduleOverrides activation script -- all three need real file content from config/, not just the flake input resolved into the Nix store. A pure flake-input-only consumer with no local checkout should drop claude/neovim/git-tools via features.exclude instead of pointing this at a path that doesn't exist.";
    };

    # Exported from Nix rather than settings.json's env block, which cannot
    # expand $HOME and differs per machine anyway.
    obsidianVault = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "${config.home.homeDirectory}/repos/obsidian";
      description = "Absolute path to the Obsidian vault, exported as OBSIDIAN_VAULT for Claude Code's vault skill. null leaves it unset.";
    };
  };

  config = {
    home.activation =
      nativeInstallerMods
      // configRepoMods
      // {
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

    home.sessionVariables = lib.mkIf (config.atelier.obsidianVault != null) {
      OBSIDIAN_VAULT = config.atelier.obsidianVault;
    };

    programs.zsh.shellAliases = installerAliases;
    programs.bash.shellAliases = installerAliases;
  };
}
