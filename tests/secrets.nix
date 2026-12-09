# modules/features/secrets.nix: how atelier.features.secrets.* translates into sops.*. Pure
# eval, not nmt: decryption is an activation-time concern (on darwin a
# launchd agent nmt cannot see), but the option translation is checkable
# directly against `.config.sops`.
{
  system,
  mkEvalCheck,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  homeDir = "/home/testuser";
  fixtureFile = "/absolute/path/to/laptop.yaml";
  hasSubstr = needle: haystack: builtins.match ".*${needle}.*" haystack != null;

  evalHome =
    name: extraConfig:
    (mkConfigsLib.mkConfigs {
      identity = testIdentity;
      configs.home.${name} = {
        system = "x86_64-linux";
        inherit extraConfig;
      };
    }).homeConfigurations.${name}.config;
  evalSopsHome =
    atelierSops: evalHome "secrets-sops-check" { atelier.features.secrets = atelierSops; };
  evalSops = atelierSops: (evalSopsHome atelierSops).sops;

  # One secret left at the default mode (file), one opted in to export.
  onHome = evalSopsHome {
    file = fixtureFile;
    secrets = {
      GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
      CONTEXT7_API_KEY = { };
    };
  };
  on = onHome.sops;
  envTemplate = on.templates."secrets-env";

  fileOnly = evalSops {
    file = fixtureFile;
    secrets.CONTEXT7_API_KEY = { };
  };

  # No file: the module's actual on/off switch. defaultSopsFile is not read
  # here: sops-nix declares it with no default, so evaluating it throws when
  # nothing set it, which is itself proof this module leaves it alone.
  off = evalSops { };

  # Secrets declared without a file: file's presence, not secrets'
  # non-emptiness, is the switch, by design and not by oversight.
  offWithSecrets = evalSops { secrets.GITHUB_PERSONAL_ACCESS_TOKEN = { }; };

  withUserSystemd =
    userSystemd:
    evalHome "secrets-sops-systemd-check" {
      atelier.features.secrets = {
        file = fixtureFile;
        secrets.GITHUB_PERSONAL_ACCESS_TOKEN = { };
        inherit userSystemd;
      };
    };
  noSystemd = withUserSystemd false;
  systemd = withUserSystemd true;

  # Reading option values never forces the sops-install-secrets derivation.
  # Forcing its drvPath catches a sops-nix input whose Go builder this
  # system's nixpkgs lacks. It is not built: a Go build under aarch64-linux
  # emulation overruns the CI job timeout.
  installSecrets =
    (mkConfigsLib.mkConfigs {
      identity = testIdentity;
      configs.home.sops-package-check = {
        inherit system;
        extraConfig.atelier.features.secrets.file = fixtureFile;
      };
    }).homeConfigurations.sops-package-check.config.sops.package;
in
{
  secrets-sops = mkEvalCheck "secrets-sops" {
    on-age-key-file = on.age.keyFile == "${homeDir}/.config/sops/age/keys.txt";
    on-skips-file-validation = !on.validateSopsFiles;
    on-default-file = on.defaultSopsFile == fixtureFile;
    on-declares-secrets =
      builtins.attrNames on.secrets == [
        "CONTEXT7_API_KEY"
        "GITHUB_PERSONAL_ACCESS_TOKEN"
      ];
    on-env-template-path = envTemplate.path == "${homeDir}/.config/secrets/env";
    on-env-template-mode = envTemplate.mode == "0400";
    on-env-template-exports-token = hasSubstr "export GITHUB_PERSONAL_ACCESS_TOKEN=" envTemplate.content;
    on-env-template-omits-file-mode-secret = !(hasSubstr "CONTEXT7_API_KEY" envTemplate.content);
    on-file-mode-secret-path =
      onHome.atelier.features.secrets.secrets.CONTEXT7_API_KEY.path
      == "${on.defaultSymlinkPath}/CONTEXT7_API_KEY";
    on-export-mode-secret-path =
      onHome.atelier.features.secrets.secrets.GITHUB_PERSONAL_ACCESS_TOKEN.path
      == on.secrets.GITHUB_PERSONAL_ACCESS_TOKEN.path;
    file-only-declares-secret = builtins.attrNames fileOnly.secrets == [ "CONTEXT7_API_KEY" ];
    file-only-env-template-is-empty = fileOnly.templates."secrets-env".content == "";
    off-declares-no-secrets = off.secrets == { };
    off-with-secrets-declares-none = offWithSecrets.secrets == { };

    # userSystemd = false: activation runs the install script directly,
    # Home Manager's own systemd steps are off, and secrets mount under
    # $XDG_STATE_HOME.
    no-systemd-activation-skips-systemctl =
      !(hasSubstr "systemctl" noSystemd.home.activation.sops-nix.data);
    no-systemd-activation-runs-installer = hasSubstr "run " noSystemd.home.activation.sops-nix.data;
    no-systemd-activation-after-write-boundary = builtins.elem "writeBoundary" noSystemd.home.activation.sops-nix.after;
    no-systemd-reload-is-empty = noSystemd.home.activation.reloadSystemd.data == "";
    no-systemd-start-services-off = !noSystemd.systemd.user.startServices;
    no-systemd-mount-point =
      noSystemd.sops.defaultSecretsMountPoint == "${homeDir}/.local/state/sops-nix/secrets.d";
    systemd-activation-uses-systemctl = hasSubstr "systemctl" systemd.home.activation.sops-nix.data;
    systemd-reload-is-set = systemd.home.activation.reloadSystemd.data != "";
    systemd-mount-point = systemd.sops.defaultSecretsMountPoint == "%r/secrets.d";
  };

  sops-install-secrets = mkEvalCheck "sops-install-secrets-eval" {
    package-derivation-evaluates = builtins.isString installSecrets.drvPath;
  };
}
