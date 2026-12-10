# Opt-in, and `enable` is the one switch: a Config that leaves it off has the
# manual ~/.config/secrets/env path (copy secrets.env.example, fill it in)
# with zero Nix involvement, and any `file` or `secrets` it sets are inert.
# Enabling it without a `file` fails an assertion.
#
# Generates sops.secrets and the ~/.config/secrets/env template purely from
# atelier.features.secrets.secrets (name to mode) and atelier.features.secrets.file (an absolute
# path). The modes are described on the atelier.features.secrets.secrets option. The
# framework has no opinion on what secrets anyone needs. file is
# deliberately a per-machine setting, not a single canonical path: if a
# service's token genuinely differs per machine (personal laptop vs. a work
# machine), point each machine at its own secrets.yaml with its own values
# under the same key names, rather than sharing one file across machines.
#
# The age private key at sops.age.keyFile below is NOT provisioned by this
# module: deliberately manual, not an activation-script fetch from any
# particular password manager. Two reasons:
#   1. Chicken-and-egg: sops/age/bw only land on PATH after a completed
#      `home-manager switch`, so an activation hook can't lean on them
#      during the very first switch on a new machine anyway.
#   2. Portability: this repo is public and meant to be forkable (see
#      CONTRIBUTING.md). Hard-wiring one password manager's CLI into the
#      only path to a working age key would make sops usage needlessly
#      dependent on it for anyone else adopting this pattern.
# Place the key yourself before setting atelier.features.secrets.file (see
# docs/setup/secrets.md):
#   mkdir -p ~/.config/sops/age && chmod 700 ~/.config/sops/age
#   <write your age private key to ~/.config/sops/age/keys.txt>
#   chmod 600 ~/.config/sops/age/keys.txt
#
# atelier.features.secrets.userSystemd = false covers Linux hosts with no user systemd
# manager to drive (nix-user-chroot, containers). sops-nix's own activation
# step restarts its systemd user service whenever `systemctl --user` reports
# a running manager; under nix-user-chroot that check can reach the host's
# manager (the chroot shares /run), which then fails to start a unit whose
# files exist only inside the chroot, and the failed step aborts the switch.
# So the step is replaced with a direct run of the same install script the
# service would have run, and Home Manager's own systemd steps are turned
# off. Secrets also move from $XDG_RUNTIME_DIR (often missing, or a per-node
# tmpfs on a cluster login node) to $XDG_STATE_HOME; no new exposure, since
# the age key that decrypts them already sits under $HOME.
{ mkFeature, lib, ... }:
let
  envFile = ".config/secrets/env";
in
mkFeature {
  description = "sops-nix secret decryption";
  optIn = true;
  # Enabling it alone fails an assertion, so the contract check names a file.
  exercise.atelier.features.secrets = {
    file = "/absolute/path/to/secrets.yaml";
    secrets.EXAMPLE_TOKEN = { };
  };
  options =
    { config, ... }:
    {
      envFile = lib.mkOption {
        type = lib.types.str;
        default = envFile;
        readOnly = true;
        internal = true;
        description = "The env file the shells source, relative to the home directory. The feature renders it when enabled with a file; with the feature off it is the manual path. Read-only: every Config sources the same location.";
      };
      file = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Absolute path to a real secrets.yaml. Required when the feature is enabled; leave the feature off to keep the manual ~/${envFile} path.";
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
                  description = "Where the secret is available. `file`: decrypted to a file of its own (see `path`) for whatever needs it to read; the value is never in a shell environment, so child processes, tmux panes and agents do not inherit it. `export`: also exported as an environment variable from ~/${envFile} in every shell, for a tool that insists on finding it in its environment. ~/${envFile} is rendered whenever atelier.features.secrets.file is set, and holds only the `export` secrets.";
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
        description = "Secrets to decrypt from atelier.features.secrets.file, keyed by their name in that file. Only meaningful when file is set.";
      };
      userSystemd = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether this Linux host runs a user systemd manager sops-nix can drive. Set false where it can't (nix-user-chroot, containers): activation then runs sops-nix's install script directly, skips Home Manager's systemd steps, and keeps decrypted secrets under $XDG_STATE_HOME instead of $XDG_RUNTIME_DIR. No effect on darwin.";
      };
    };
  home =
    {
      cfg,
      config,
      lib,
      pkgs,
      atelierLib,
      ...
    }:
    let
      sopsFile = cfg.file;
      secretNames = lib.attrNames cfg.secrets;
      exportedNames = lib.attrNames (lib.filterAttrs (_: s: s.mode == "export") cfg.secrets);
      inherit (atelierLib) doctorChecks;
      withoutSystemd = pkgs.stdenv.hostPlatform.isLinux && !cfg.userSystemd;

      # The service's own Environment, so plugins and gpg still resolve. Empty
      # values are dropped: `env PATH=` would blank PATH for the script.
      sopsEnv = lib.filterAttrs (_: v: v != "") config.sops.environment;
      installSecrets = lib.concatStringsSep " " (
        lib.optional (sopsEnv != { })
          "env ${lib.escapeShellArgs (lib.mapAttrsToList (n: v: "${n}=${v}") sopsEnv)}"
        ++ lib.toList config.systemd.user.services.sops-nix.Service.ExecStart
      );
    in
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = sopsFile != null;
            message = "atelier.features.secrets is enabled but atelier.features.secrets.file is not set: name the sops secrets file, or leave the feature off.";
          }
        ];
      }
      (lib.mkIf (sopsFile != null) (
        lib.mkMerge [
          (lib.mkIf withoutSystemd {
            sops.defaultSecretsMountPoint = lib.mkDefault "${config.xdg.stateHome}/sops-nix/secrets.d";
            home.activation.sops-nix = lib.mkForce (
              lib.hm.dag.entryAfter [ "writeBoundary" ] ''
                run ${installSecrets}
              ''
            );
            systemd.user.startServices = false;
            # Would daemon-reload a manager that can't read this generation's
            # unit files.
            home.activation.reloadSystemd = lib.mkForce (lib.hm.dag.entryAfter [ "linkGeneration" ] "");
          })
          (lib.mkIf (secretNames != [ ]) {
            atelier.doctor.checks.secrets = doctorChecks.secrets (
              lib.genAttrs secretNames (name: config.sops.secrets.${name}.path)
            );
          })
          {
            sops = {
              age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";

              # sops-nix's default (true) means "this sopsFile must live in the Nix
              # store", checked by a build-time (sandboxed) check phase that literally
              # opens the file; fundamentally incompatible with sopsFile pointing at
              # a real, private, out-of-repo path, which is the entire point of this
              # module. Verified directly: a real `nix build` failed with EACCES
              # opening the file from inside the sandbox before this was set. sops-nix
              # itself documents this exact escape hatch for exactly this case;
              # decryption still only ever happens at activation time regardless.
              validateSopsFiles = false;

              defaultSopsFile = sopsFile;

              secrets = lib.genAttrs secretNames (_: { });

              # Renders straight to the same path envLocalInit (core/shell.nix) already
              # sources on every shell. Always rendered, empty when nothing
              # exports, so a secret demoted from export does not linger in shells.
              templates."secrets-env" = {
                path = "${config.home.homeDirectory}/${cfg.envFile}";
                mode = "0400";
                content = lib.concatMapStrings (name: ''
                  export ${name}="${config.sops.placeholder.${name}}"
                '') exportedNames;
              };
            };
          }
        ]
      ))
    ];
}
