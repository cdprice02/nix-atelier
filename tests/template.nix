# The consumer template: its flake evaluates, and the eval script it ships.
{
  inputs,
  lib,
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
      brewActivation = laptop.system.activationScripts.homebrew.text;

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

      # `just switch --offline` carries the Homebrew switches in brew.env at
      # run time; a build-time setting would make that file redundant.
      template-homebrew-online = mkEvalCheck "template-homebrew-online" {
        activation-sets-no-auto-update-never = !(lib.hasInfix "HOMEBREW_NO_AUTO_UPDATE" brewActivation);
        activation-sets-no-upgrade-never = !(lib.hasInfix "--no-upgrade" brewActivation);
        activation-runs-bundle = lib.hasInfix "brew bundle" brewActivation;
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

      switchScript = ../templates/default/scripts/switch.sh;
      # Every stub records what it saw; nh also copies brew.env while it runs.
      stubBin = pkgs.runCommand "switch-stubs" { } ''
        mkdir -p $out/bin
        cat > $out/bin/nix <<'EOS'
        #!/bin/sh
        printf '%s' "$STUB_NAMES"
        EOS
        cat > $out/bin/uname <<'EOS'
        #!/bin/sh
        echo "$STUB_UNAME"
        EOS
        cat > $out/bin/hostname <<'EOS'
        #!/bin/sh
        echo laptop
        EOS
        cat > $out/bin/nh <<'EOS'
        #!/bin/sh
        echo "$*" >> "$STUB_LOG"
        if [ -e "$HOME/.homebrew/brew.env" ]; then
          cp "$HOME/.homebrew/brew.env" "$STUB_SEEN"
        fi
        [ -z "$STUB_NH_SLEEP" ] || { : > "$STUB_STARTED"; sleep "$STUB_NH_SLEEP"; }
        exit "''${STUB_NH_STATUS:-0}"
        EOS
        chmod +x $out/bin/*
      '';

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

      template-switch-script = pkgs.runCommand "template-switch-script" { } ''
        export PATH=${stubBin}/bin:${pkgs.coreutils}/bin:${pkgs.gnugrep}/bin
        export STUB_NAMES=laptop
        export STUB_NH_STATUS=0 STUB_NH_SLEEP=
        export STUB_LOG=$PWD/log STUB_SEEN=$PWD/seen STUB_STARTED=$PWD/started
        run() {
          rm -rf home log seen started err; mkdir home; export HOME=$PWD/home
          [ -z "$SETUP" ] || eval "$SETUP"
          ${pkgs.bash}/bin/bash ${switchScript} "$@" >out 2>err && echo 0 > status || echo $? > status
        }
        brewenv=home/.homebrew/brew.env

        # Without --offline nh receives the original arguments and nothing is written.
        STUB_UNAME=Darwin SETUP= run laptop -n
        [ "$(cat status)" = 0 ] || { echo "plain run failed"; cat err; exit 1; }
        [ "$(cat log)" = "darwin switch -n -H laptop ." ] || { echo "args changed: $(cat log)"; exit 1; }
        [ ! -e home/.homebrew ] || { echo "plain run wrote under .homebrew"; exit 1; }
        [ ! -s err ] || { echo "plain run printed a hint"; cat err; exit 1; }

        # A first argument that is a flag falls back to the hostname.
        STUB_UNAME=Darwin SETUP= run --offline
        [ "$(cat log)" = "darwin switch --offline -H laptop ." ] || { echo "flag-first args: $(cat log)"; exit 1; }

        # With --offline nh gets the flag, and sees both variables while it runs.
        STUB_UNAME=Darwin SETUP= run laptop --offline -n
        [ "$(cat status)" = 0 ] || { echo "offline run failed"; cat err; exit 1; }
        [ "$(cat log)" = "darwin switch --offline -n -H laptop ." ] || { echo "offline args: $(cat log)"; exit 1; }
        grep -qx HOMEBREW_NO_AUTO_UPDATE=1 seen || { echo "no update var"; exit 1; }
        grep -qx HOMEBREW_BUNDLE_NO_UPGRADE=1 seen || { echo "no upgrade var"; exit 1; }
        [ ! -e $brewenv ] || { echo "brew.env left behind"; exit 1; }

        # The file is removed when nh fails, and the run points at the fix.
        STUB_UNAME=Darwin STUB_NH_STATUS=3 SETUP= run laptop --offline
        [ "$(cat status)" = 3 ] || { echo "nh status lost: $(cat status)"; exit 1; }
        [ ! -e $brewenv ] || { echo "brew.env left after failure"; exit 1; }
        grep -q "rerun without --offline" err || { echo "no hint"; cat err; exit 1; }

        # A SIGTERM mid-run still cleans up.
        rm -rf home log seen started; mkdir home; export HOME=$PWD/home
        STUB_UNAME=Darwin STUB_NH_SLEEP=2 ${pkgs.bash}/bin/bash ${switchScript} laptop --offline >out 2>err &
        pid=$!
        for _ in $(seq 100); do [ -e started ] && break; sleep 0.1; done
        [ -e started ] || { echo "nh never started"; exit 1; }
        kill -TERM $pid
        wait $pid || true
        [ ! -e $brewenv ] || { echo "brew.env left after SIGTERM"; exit 1; }

        # An unmarked brew.env is the user's: refuse, never call nh, leave it.
        STUB_UNAME=Darwin SETUP='mkdir -p home/.homebrew; echo HOMEBREW_CASK_OPTS=x > home/.homebrew/brew.env' run laptop --offline
        [ "$(cat status)" != 0 ] || { echo "unmarked file did not refuse"; exit 1; }
        [ ! -e log ] || { echo "nh ran despite the refusal"; exit 1; }
        [ "$(cat $brewenv)" = HOMEBREW_CASK_OPTS=x ] || { echo "user file touched"; exit 1; }

        # An online run leaves the user's file alone too.
        STUB_UNAME=Darwin SETUP='mkdir -p home/.homebrew; echo HOMEBREW_CASK_OPTS=x > home/.homebrew/brew.env' run laptop
        [ "$(cat status)" = 0 ] && [ "$(cat $brewenv)" = HOMEBREW_CASK_OPTS=x ] || { echo "online run touched the user file"; exit 1; }

        # A marked file from a killed run is removed at the next start, even online.
        STUB_UNAME=Darwin SETUP='mkdir -p home/.homebrew; printf "# written by just switch --offline; safe to delete\nHOMEBREW_NO_AUTO_UPDATE=1\n" > home/.homebrew/brew.env' run laptop
        [ "$(cat status)" = 0 ] || { echo "stale cleanup run failed"; exit 1; }
        [ ! -e $brewenv ] || { echo "stale marked file kept"; exit 1; }
        [ ! -e seen ] || { echo "nh saw a stale file"; exit 1; }

        # Linux has no Homebrew: the flag is forwarded and nothing is written.
        STUB_UNAME=Linux SETUP= run laptop --offline
        [ "$(cat status)" = 0 ] || { echo "linux run failed"; cat err; exit 1; }
        [ "$(cat log)" = "home switch --offline -c laptop -b bk ." ] || { echo "linux args: $(cat log)"; exit 1; }
        [ ! -e home/.homebrew ] || { echo "linux run wrote .homebrew"; exit 1; }
        touch $out
      '';
    };
}
