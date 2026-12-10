# Runs the eval script the template ships, against a stand-in `nix`, because
# the failure paths (a flake that does not evaluate, one broken Config among
# several) cannot be produced inside a build sandbox with a real flake.
{ pkgs, ... }:
let
  stubNix = pkgs.writeShellScriptBin "nix" ''
    case "$1" in
      flake)
        [ "$STUB_SHOW" = fail ] && exit 1
        echo "$STUB_SHOW" ;;
      eval)
        shift
        case "$*" in
          *--apply*) printf '%s' "$STUB_NAMES" ;;
          *) echo "$*" >> "$STUB_LOG"
             case "$*" in *"$STUB_BAD"*) exit 1 ;; esac ;;
        esac ;;
    esac
  '';
  script = ../templates/default/scripts/eval-configs.sh;
in
{
  template-eval-script = pkgs.runCommand "template-eval-script" { } ''
    export PATH=${stubNix}/bin:${pkgs.coreutils}/bin:${pkgs.gnugrep}/bin
    export STUB_LOG=$PWD/log
    run() { : > "$STUB_LOG"; ${pkgs.bash}/bin/bash ${script} >out 2>err && echo 0 > status || echo $? > status; }

    # A flake that fails to evaluate must not read as "no Configs, all good".
    STUB_SHOW=fail STUB_NAMES= STUB_BAD=none run
    [ "$(cat status)" != 0 ] || { echo "flake failure exited 0"; exit 1; }
    ! grep -q "evaluated cleanly" out || { echo "flake failure claimed success"; exit 1; }

    # A flake with no Configs is an error, not a pass.
    STUB_SHOW='{}' STUB_NAMES= STUB_BAD=none run
    [ "$(cat status)" != 0 ] || { echo "empty flake exited 0"; exit 1; }

    # One broken Config fails the run, and the ones after it are still tried.
    STUB_SHOW='{"homeConfigurations":{}}' STUB_NAMES=$'bad\nwith space\ngood' STUB_BAD='"bad"' run
    [ "$(cat status)" != 0 ] || { echo "broken Config exited 0"; exit 1; }
    grep -q "1 of 3 Configs failed" err || { echo "no failure summary"; cat err; exit 1; }
    grep -q 'with space' "$STUB_LOG" || { echo "name with a space was split"; exit 1; }
    grep -q 'good' "$STUB_LOG" || { echo "stopped at the first failure"; exit 1; }

    # Everything evaluating exits 0 and counts the Configs.
    STUB_SHOW='{"homeConfigurations":{}}' STUB_NAMES=$'a\nb' STUB_BAD=none run
    [ "$(cat status)" = 0 ] || { echo "clean run failed"; cat err; exit 1; }
    grep -q "All 2 Configs evaluated cleanly" out || { echo "wrong count"; cat out; exit 1; }
    touch $out
  '';
}
