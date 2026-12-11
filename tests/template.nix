# The consumer template: its flake evaluates, and the eval script it ships.
{
  inputs,
  mkEvalCheck,
  nixosHardwareStub,
  pkgs,
  self,
  testIdentity,
  ...
}:
{
  lint =
    let
      outputs = (import ../templates/default/flake.nix).outputs {
        inherit self;
        inherit (inputs) flake-parts;
        nix-atelier = self;
      };
      # The `work` Config wires configs/work.nix through `modules`, the path a
      # consumer's own Config module takes.
      work = outputs.homeConfigurations.work.config;
      hasPackage = name: builtins.any (p: (p.pname or p.name or "") == name) work.home.packages;
      gitUser = work.programs.git.settings.user;
      laptop = outputs.darwinConfigurations.laptop.config;

      # The framework sets no stateVersion: a Config that leaves it out fails
      # when the value is read, instead of silently taking a default.
      bare = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
        imports = [ self.flakeModules.default ];
        systems = [ "x86_64-linux" ];
        atelier = {
          identity = testIdentity;
          configs = {
            home.bare.system = "x86_64-linux";
            darwin.bare.system = "aarch64-darwin";
            nixos.bare = {
              system = "x86_64-linux";
              hardwareModule = nixosHardwareStub;
            };
          };
        };
      };
      fails = value: !(builtins.tryEval (builtins.deepSeq value value)).success;

    in
    {
      template-default = mkEvalCheck "template-default" {
        dispatches-configs =
          builtins.attrNames outputs.homeConfigurations == [
            "full"
            "work"
          ]
          && builtins.attrNames outputs.darwinConfigurations == [ "laptop" ];
      };

      template-state-version = mkEvalCheck "template-state-version" {
        home-sets-it = work.home.stateVersion == "26.11";
        darwin-system-sets-it = laptop.system.stateVersion == 6;
        darwin-home-sets-it = laptop.home-manager.users.yourusername.home.stateVersion == "26.11";
        home-required = fails bare.homeConfigurations.bare.config.home.stateVersion;
        darwin-required = fails bare.darwinConfigurations.bare.config.system.stateVersion;
        nixos-required = fails bare.nixosConfigurations.bare.config.system.stateVersion;
      };

      template-config-module = mkEvalCheck "template-config-module" {
        config-package = hasPackage "hello";
        config-session-variable =
          (work.home.sessionVariables.MY_WORK_ONLY_VAR or null) == "some-config-specific-value";
        git-name-overridden = (gitUser.name or null) == "Your Work Name";
        git-email-overridden = (gitUser.email or null) == "you@work.example.com";
        feature-disabled-in-module = !work.atelier.features.k8s.enable;
      };
    };
  perSystem =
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
    };
}
