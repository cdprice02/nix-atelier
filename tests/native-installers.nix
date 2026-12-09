# Runs the activation scripts that atelier.nativeInstallers renders, to prove
# the sha256 contract end to end: a matching download runs, a mismatching one
# records an activation failure and never runs. Not an nmt test: nmt renders
# the script but never executes it.
#
# `activationFor` takes a nativeInstallers list and returns the home.activation
# attrset of a real configuration declaring it (built through mkConfigs), so the
# scripts come from the module interface and not from the renderer directly.
{
  pkgs,
  system,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  activationFor =
    installers:
    (mkConfigsLib.mkConfigs {
      identity = testIdentity;
      configs.home.native-installers = {
        inherit system;
        tier = "minimal";
        extraConfig.atelier.nativeInstallers = installers;
      };
    }).homeConfigurations.native-installers.config.home.activation;

  failures = import ../modules/lib/activation-failures.nix;

  # Local install scripts served over file://, each leaving a marker in $HOME.
  installer =
    name:
    pkgs.writeText "install-${name}.sh" ''
      touch "$HOME/ran-${name}"
    '';
  entry = name: sha256: {
    binary = name;
    url = "file://${installer name}";
    inherit sha256;
  };
  activation = activationFor [
    (entry "verified" (builtins.hashFile "sha256" (installer "verified")))
    # Pinned to a different script's hash, so the download cannot match.
    (entry "tampered" (builtins.hashFile "sha256" (installer "verified")))
    (entry "unpinned" null)
  ];
  script = name: activation.${name}.data;
  run =
    name:
    pkgs.writeText "run-${name}.sh" ''
      set -eu
      DRY_RUN_CMD=
      ${script name}
      ${failures.report}
    '';
in
{
  native-installer-sha256 =
    pkgs.runCommand "check-native-installer-sha256" { nativeBuildInputs = [ pkgs.bash ]; }
      ''
        export HOME=$PWD/home
        mkdir -p "$HOME/.local/bin"

        # Matching sha256: downloaded, verified, run.
        bash ${run "nativeInstaller-verified"} 2> ok.err
        [ -e "$HOME/ran-verified" ] || { echo "verified installer did not run"; cat ok.err; exit 1; }

        # Mismatching sha256: recorded, switch fails, installer never runs.
        if bash ${run "nativeInstaller-tampered"} 2> bad.err; then
          echo "a sha256 mismatch must fail the switch"; exit 1
        fi
        [ ! -e "$HOME/ran-tampered" ] || { echo "mismatching installer ran"; exit 1; }
        grep -q -- '  - tampered native installer: the download does not match the pinned sha256' bad.err \
          || { echo "mismatch not recorded:"; cat bad.err; exit 1; }

        # No sha256: piped as before.
        bash ${run "nativeInstaller-unpinned"} 2> un.err
        [ -e "$HOME/ran-unpinned" ] || { echo "unpinned installer did not run"; cat un.err; exit 1; }

        touch $out
      '';
}
