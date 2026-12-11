# Features: the contract every declaration meets, then each feature's own
# behaviour. `lint` holds the system-independent checks, `perSystem` the ones
# that run a script for the current system.
{
  declarations,
  featuresOff,
  featuresOn,
  lib,
  mkEvalCheck,
  mkFeature,
  mkFixture,
  nixosHardwareStub,
  pkgs,
  self,
  system,
  testIdentity,
  tier,
  tiers,
  ...
}:
{
  lint =
    (
      # The feature contract, checked for every declaration in modules/features/ from
      # one table. A new feature file is covered with no edit here; a new rule is
      # one entry in `rules`.
      #
      # A feature is expected to: say what it is, declare its own enable option,
      # change the build when enabled, change nothing when disabled again, and sit in
      # exactly the tiers it declares. Unsupported systems are checked against a
      # planted feature rather than a real one, so no shipped feature needs a
      # throwaway `unsupported` list.
      let
        names = builtins.attrNames declarations;

        homeSystem = "x86_64-linux";
        darwinSystem = "aarch64-darwin";

        disabled = n: { atelier.features.${n}.enable = lib.mkForce false; };

        # Every configuration the rules compare, built in one fixture.
        # `on` enables the feature alone; `off` removes it; `forcedOff` enables it
        # then overrides the enable, so nothing may leak out of the disabled gate.
        exercised = n: declarations.${n}.exercise or { };
        homeFor = n: {
          "${n}-on" = {
            system = homeSystem;
            modules = [
              (tier "minimal")
              (featuresOn [ n ])
              (exercised n)
            ];
          };
          "${n}-forced-off" = {
            system = homeSystem;
            modules = [
              (tier "minimal")
              (featuresOn [ n ])
              (exercised n)
              (disabled n)
            ];
          };
        };
        darwinFor = n: {
          "${n}-on" = {
            system = darwinSystem;
            modules = [
              (featuresOn [ n ])
              (exercised n)
            ];
          };
          "${n}-off" = {
            system = darwinSystem;
            modules = [ (featuresOff [ n ]) ];
          };
          "${n}-forced-off" = {
            system = darwinSystem;
            modules = [
              (featuresOff [ n ])
              (exercised n)
              (disabled n)
            ];
          };
        };
        nixosFor =
          n:
          lib.mapAttrs (
            _: c:
            c
            // {
              system = homeSystem;
              gui.enable = true;
              hardwareModule = nixosHardwareStub;
            }
          ) (darwinFor n);

        withSystemHalf = kind: lib.filter (n: declarations.${n}.system ? ${kind}) names;
        merged = lib.foldl' lib.recursiveUpdate { };

        configs = mkFixture {
          configs = {
            home = merged (
              map homeFor names
              ++ [
                {
                  base = {
                    system = homeSystem;
                    modules = [ (tier "minimal") ];
                  };
                  tier-minimal = {
                    system = homeSystem;
                    modules = [ (tier "minimal") ];
                  };
                  tier-full = {
                    system = homeSystem;
                    modules = [ (tier "full") ];
                  };
                }
              ]
            );
            darwin = merged (map darwinFor (withSystemHalf "darwin"));
            nixos = merged (map nixosFor (withSystemHalf "nixos"));
          };
        };

        # Cheap observables, not derivation paths: forcing a derivation path
        # instantiates every package of the whole closure, which is what made this
        # check slow. Option sets such as `services` are not scanned: they hold
        # removed options whose read aborts evaluation. A feature that changes the build changes at least one of these.
        pkgNames = ps: map (p: p.name or "?") ps;
        homeFp =
          c:
          builtins.toJSON {
            packages = pkgNames c.home.packages;
            files = lib.attrNames c.home.file;
            variables = lib.attrNames c.home.sessionVariables;
            activation = lib.attrNames c.home.activation;
            xdg = lib.attrNames c.xdg.configFile;
          };
        darwinFp =
          c:
          builtins.toJSON {
            packages = pkgNames c.environment.systemPackages;
            casks = c.homebrew.casks;
            brews = c.homebrew.brews;
            launchd = lib.attrNames c.launchd.daemons;
          };
        nixosFp =
          c:
          builtins.toJSON {
            packages = pkgNames c.environment.systemPackages;
            units = lib.attrNames c.systemd.services;
          };
        homeAt = c: homeFp configs.homeConfigurations.${c}.config;
        darwinAt = c: darwinFp configs.darwinConfigurations.${c}.config;
        nixosAt = c: nixosFp configs.nixosConfigurations.${c}.config;

        # The home, and each system half the feature has, as (off, on,
        # forced-off) observable triples.
        builds =
          n:
          [
            {
              off = homeAt "base";
              on = homeAt "${n}-on";
              forcedOff = homeAt "${n}-forced-off";
            }
          ]
          ++ lib.optional (declarations.${n}.system ? darwin) {
            off = darwinAt "${n}-off";
            on = darwinAt "${n}-on";
            forcedOff = darwinAt "${n}-forced-off";
          }
          ++ lib.optional (declarations.${n}.system ? nixos) {
            off = nixosAt "${n}-off";
            on = nixosAt "${n}-on";
            forcedOff = nixosAt "${n}-forced-off";
          };

        # name -> condition, for one feature. Each rule is one line.
        rules = n: d: {
          # `?` guards, not tryEval: a missing attribute is not a catchable throw.
          described = d ? description && builtins.isString d.description && d.description != "";
          declares-enable =
            configs.homeConfigurations."${n}-on".config.atelier.features ? ${n}
            && configs.homeConfigurations."${n}-on".config.atelier.features.${n} ? enable
            && builtins.isBool configs.homeConfigurations."${n}-on".config.atelier.features.${n}.enable;
          enable-changes-the-build = lib.any (b: b.on != b.off) (builds n);
          disable-removes-the-change = lib.all (b: b.forcedOff == b.off) (builds n);
        };

        enabledIn =
          tier:
          let
            features = configs.homeConfigurations."tier-${tier}".config.atelier.features;
          in
          lib.filter (n: features ? ${n} && features.${n} ? enable && features.${n}.enable) names;
        tierRules = lib.mapAttrs' (
          tier: declared:
          lib.nameValuePair "tier-${tier}-defaults-match-declared-set" (enabledIn tier == declared)
        ) tiers;

        featureRules = lib.concatMapAttrs (
          n: d: lib.mapAttrs' (rule: ok: lib.nameValuePair "${n}-${rule}" ok) (rules n d)
        ) declarations;

        # A feature that cannot build on `system`: off by default, an assertion when
        # enabled, fine on another system.
        planted =
          (mkFeature "planted-unsupported" {
            description = "a feature that cannot build on this system";
            unsupported = [ homeSystem ];
          }).module;
        plantedHome =
          extraModule:
          (mkFixture {
            configs.home.planted = {
              system = homeSystem;
              modules = [
                { imports = [ planted ]; }
                extraModule
              ];
            };
          }).homeConfigurations.planted.config;
        # Home Manager throws its failed assertions on first access to the config.
        evaluates = c: (builtins.tryEval (builtins.deepSeq c.home.homeDirectory true)).success;

      in
      {
        feature-contract = mkEvalCheck "feature-contract" (
          featureRules
          // tierRules
          // {
            unsupported-is-off-by-default = !(plantedHome { }).atelier.features.planted-unsupported.enable;
            unsupported-enabled-is-an-assertion =
              !evaluates (plantedHome {
                atelier.features.planted-unsupported.enable = true;
              });
          }
        );
      }
    )
    // (
      # The bitwarden feature: the CLI wherever it is selected, the desktop app only
      # with a GUI (Linux package, darwin cask), and nothing at all in a Config that
      # leaves it out.
      let
        configs = mkFixture {
          configs.home = {
            bw-minimal = {
              system = "x86_64-linux";
              modules = [ (tier "minimal") ];
            };
            bw-minimal-gui = {
              system = "x86_64-linux";
              gui.enable = true;
              modules = [ (tier "minimal") ];
            };
            bw-full.system = "x86_64-linux";
            bw-full-gui = {
              system = "x86_64-linux";
              gui.enable = true;
            };
            bw-full-excluded = {
              system = "x86_64-linux";
              gui.enable = true;
              modules = [ (featuresOff [ "bitwarden" ]) ];
            };
          };
          configs.darwin = {
            bw-darwin.system = "aarch64-darwin";
            bw-darwin-excluded = {
              system = "aarch64-darwin";
              modules = [ (featuresOff [ "bitwarden" ]) ];
            };
          };
        };
        names = map (p: p.pname or p.name);
        home = name: names configs.homeConfigurations.${name}.config.home.packages;
        darwinHm =
          name:
          names
            configs.darwinConfigurations.${name}.config.home-manager.users.${testIdentity.username}.home.packages;
        casks = name: map (c: c.name) configs.darwinConfigurations.${name}.config.homebrew.casks;
        hasAny = builtins.any (lib.hasInfix "bitwarden");

      in
      {
        bitwarden = mkEvalCheck "bitwarden" {
          minimal-has-none = !(hasAny (home "bw-minimal"));
          minimal-gui-has-none = !(hasAny (home "bw-minimal-gui"));
          excluded-has-none = !(hasAny (home "bw-full-excluded"));
          full-has-cli = builtins.elem "bitwarden-cli" (home "bw-full");
          full-headless-skips-desktop = !(builtins.elem "bitwarden-desktop" (home "bw-full"));
          full-gui-has-cli = builtins.elem "bitwarden-cli" (home "bw-full-gui");
          full-gui-has-desktop = builtins.elem "bitwarden-desktop" (home "bw-full-gui");
          darwin-has-cli = builtins.elem "bitwarden-cli" (darwinHm "bw-darwin");
          darwin-has-cask = builtins.elem "bitwarden" (casks "bw-darwin");
          darwin-excluded-has-no-cli = !(hasAny (darwinHm "bw-darwin-excluded"));
          darwin-excluded-has-no-cask = !(builtins.elem "bitwarden" (casks "bw-darwin-excluded"));
        };
      }
    )
    // (
      # atelier.env.caBundle: the default must keep the Debian path on Linux and
      # export nothing on darwin, and setting it must reach every variable that
      # points tools at the bundle.
      let
        vars = [
          "SSL_CERT_FILE"
          "NIX_SSL_CERT_FILE"
          "REQUESTS_CA_BUNDLE"
          "NODE_EXTRA_CA_CERTS"
        ];
        sessionVariables =
          system: extra:
          (mkFixture {
            configs.home.ca-bundle-check = {
              inherit system;
              modules = [ extra ];
            };
          }).homeConfigurations.ca-bundle-check.config.home.sessionVariables;
        defaultLinux = sessionVariables "x86_64-linux" { };
        defaultDarwin = sessionVariables "aarch64-darwin" { };
        custom = "/etc/pki/tls/certs/ca-bundle.crt";
        setLinux = sessionVariables "x86_64-linux" { atelier.env.caBundle = custom; };

      in
      {
        ca-bundle = mkEvalCheck "ca-bundle" {
          linux-default-is-debian-path = builtins.all (
            v: defaultLinux.${v} == "/etc/ssl/certs/ca-certificates.crt"
          ) vars;
          darwin-default-exports-nothing = builtins.all (v: !(defaultDarwin ? ${v})) vars;
          override-reaches-every-variable = builtins.all (v: setLinux.${v} == custom) vars;
        };
      }
    )
    // (
      # The git commit identity derived from the Config's identity: the GitHub
      # noreply address, with or without the numeric user id.
      let
        configs = mkFixture {
          configs.home = {
            with-id = {
              system = "x86_64-linux";
              identity.github.id = 4242;
            };
            without-id.system = "x86_64-linux";
          };
        };
        commitEmail = name: configs.homeConfigurations.${name}.config.programs.git.settings.user.email;

      in
      {
        git-identity = mkEvalCheck "git-identity" {
          noreply-with-id = commitEmail "with-id" == "4242+testuser@users.noreply.github.com";
          noreply-without-id = commitEmail "without-id" == "testuser@users.noreply.github.com";
        };
      }
    )
    // (
      # atelier.dotfiles: each entry defaults to its pinned flake input, linked
      # from the store at its target; a local `source` is linked live instead;
      # excluding the feature that owns an entry drops it.
      let
        configs = mkFixture {
          configs.home = {
            fresh = {
              system = "x86_64-linux";
            };
            live = {
              system = "x86_64-linux";
              modules = [ { atelier.dotfiles.nvim.source = "/home/testuser/repos/nvim-config"; } ];
            };
            moved = {
              system = "x86_64-linux";
              modules = [ { atelier.dotfiles.claude.target = ".config/claude"; } ];
            };
            own = {
              system = "x86_64-linux";
              modules = [
                {
                  atelier.dotfiles.notes = {
                    source = "/home/testuser/repos/notes";
                    target = "notes";
                  };
                }
              ];
            };
            vault = {
              system = "x86_64-linux";
              modules = [ { atelier.features.claude.obsidianVault = "/home/testuser/notes"; } ];
            };
            relative = {
              system = "x86_64-linux";
              modules = [ { atelier.dotfiles.nvim.source = "repos/nvim-config"; } ];
            };
            minimal = {
              system = "x86_64-linux";
              modules = [ (tier "minimal") ];
            };
          };
        };
        cfg = name: configs.homeConfigurations.${name}.config;
        files = name: (cfg name).home.file;
        source = name: target: toString (files name).${target}.source;
        input = name: toString self.inputs.${name};
        # mkOutOfStoreSymlink names its store symlink hm_<basename of the target>.
        linkedLive = name: target: lib.hasInfix "-hm_" (baseNameOf (source name target));
        recursive = name: target: (files name).${target}.recursive;

        # What the old layout gave: `just link-skills` linked every skill (a
        # directory holding a SKILL.md) of these buckets of the skills repo into
        # claude-config's skills/.
        promotedSkills =
          lib.concatMap
            (
              bucket:
              let
                dir = "${self.inputs.skills}/skills/${bucket}";
              in
              lib.optionals (builtins.pathExists dir) (
                lib.filter (name: builtins.pathExists "${dir}/${name}/SKILL.md") (
                  builtins.attrNames (builtins.readDir dir)
                )
              )
            )
            [
              "engineering"
              "productivity"
              "atelier"
            ];
        linkedSkills = builtins.attrNames (builtins.readDir "${self.inputs.claude-config}/skills");
        gitConfig = name: (cfg name).xdg.configFile."git/config".text;

      in
      {
        dotfiles = mkEvalCheck "dotfiles" {
          claude-defaults-to-pinned-input-composed-with-skills = lib.hasSuffix "-claude-config/claude" (
            source "fresh" ".claude"
          );
          nvim-defaults-to-pinned-input = source "fresh" ".config/nvim" == input "nvim-config";
          gitalias-defaults-to-pinned-input = source "fresh" ".config/git/gitalias" == input "gitalias";
          pinned-inputs-link-without-a-live-checkout =
            !(builtins.any (n: linkedLive "fresh" n) [
              ".claude"
              ".config/nvim"
              ".config/git/gitalias"
            ]);
          store-source-is-a-directory-of-per-file-links = builtins.all (n: recursive "fresh" n) [
            ".claude"
            ".config/nvim"
            ".config/git/gitalias"
          ];
          live-source-is-one-link = !(recursive "live" ".config/nvim");
          claude-links-the-skills-the-old-layout-gave =
            lib.sort lib.lessThan linkedSkills == lib.sort lib.lessThan promotedSkills;
          local-source-links-that-path-live = linkedLive "live" ".config/nvim";
          local-source-leaves-other-entries-pinned = source "live" ".claude" == source "fresh" ".claude";
          target-moves-the-link = (files "moved") ? ".config/claude" && !(files "moved") ? ".claude";
          config-declares-its-own-entry = linkedLive "own" "notes";
          relative-source-is-rejected = !(builtins.tryEval (source "relative" ".config/nvim")).success;
          vault-is-not-exported-by-default = !((cfg "fresh").home.sessionVariables ? OBSIDIAN_VAULT);
          vault-is-exported-when-set =
            (cfg "vault").home.sessionVariables.OBSIDIAN_VAULT == "/home/testuser/notes";
          gitalias-include-follows-its-target = lib.hasInfix "/.config/git/gitalias/gitalias.txt" (
            gitConfig "fresh"
          );
          tool-feature-owns-its-entry = !(files "minimal" ? ".claude") && !(files "minimal" ? ".config/nvim");
          git-still-links-gitalias-without-features = files "minimal" ? ".config/git/gitalias";
        };
      }
    );
  perSystem =
    let
      activationFor =
        installers:
        (mkFixture {
          configs.home.native-installers = {
            inherit system;
            modules = [
              (tier "minimal")
              { atelier.nativeInstallers = installers; }
            ];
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
        pkgs.runCommand "native-installer-sha256" { nativeBuildInputs = [ pkgs.bash ]; }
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
    };
}
