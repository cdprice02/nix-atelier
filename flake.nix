{
  description = "nix system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Backs the opt-in nix-index feature. Its Home Manager module builds from
    # Home Manager's own pkgs, so following nixpkgs costs nothing and keeps a
    # second nixpkgs out of the lock.
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    caret = {
      url = "github:cdprice02/caret";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Always imported, inert unless atelier.sops.file is set: see
    # modules/secrets-sops.nix.
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # darwin-only: Spotlight/Launchpad trampolines for Nix-installed apps. Its
    # own nixpkgs is a stable release; following ours keeps a second nixpkgs
    # out of the lock.
    mac-app-util = {
      url = "github:hraban/mac-app-util";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };
    # darwin-only: installs and pins Homebrew itself. Declarative taps are not
    # used (mutable taps), so the homebrew-core/cask flake inputs are omitted.
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # home-manager's own module test framework (see tests/nmt/harness.nix).
    # Test-only, no runtime footprint in any real config, but a real flake
    # input rather than a hand-pinned fetchTarball so it rides `just update`
    # and Dependabot's lock-file visibility the same as everything else this
    # framework depends on. Has no flake.nix of its own (confirmed directly),
    # so flake = false; pinned to its v0.5.1 tag, the same release the
    # previous fetchTarball pin used.
    nmt = {
      url = "git+https://git.sr.ht/~rycee/nmt?ref=refs/tags/v0.5.1";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      caret,
      nix-index-database,
      sops-nix,
      mac-app-util,
      nix-homebrew,
      treefmt-nix,
      nmt,
      ...
    }:
    let
      # ── Identity ────────────────────────────────────────────────────────────
      # A placeholder, deliberately: this repo is consumed, not forked and
      # edited (see templates/default/flake.nix, which is the real
      # example now). homeConfigurations/darwinConfigurations/
      # nixosConfigurations below exist to prove lib.mkConfigs works
      # standalone (this repo is the first real caller of its own library),
      # not to be switched to on a real machine. A real identity, and any
      # real per-machine values (sopsFile, aws.profile, native installers,
      # private config repos), belong in a consumer's own flake.nix instead,
      # set via lib.mkConfigs's identity/extraConfig arguments -- never here,
      # since this repo is public and this value is committed.
      userBase = {
        username = "yourusername";
        name = "Your Name";
        email = "you@example.com";
        github.user = "yourgithubname";
      };
      # ── Systems ────────────────────────────────────────────────────────────
      # The resolved pkgs/home-manager/nix-darwin: one cohesive unit
      # (lib/systems.nix), shared between this file's own config
      # construction below and lib/mkConfigs.nix. Fails evaluation on a
      # release-pair mismatch rather than warning (HM's own
      # home.enableNixpkgsReleaseCheck only warns, which is easy to miss);
      # update both inputs of the pair together (`just update`, which never
      # updates a single input).
      systemsLib = import ./lib/systems.nix {
        inherit nixpkgs home-manager nix-darwin;
      };
      inherit (systemsLib)
        allSystems
        pkgsFor
        ;

      # user is threaded into every module via specialArgs. mkUser lives in
      # lib/mkConfigs.nix rather than here: it has no real dependency
      # on this file beyond a source location, and the nmt harness's testUser
      # goes through the same derivation.
      user = mkConfigsLib.mkUser userBase;

      treefmtEval = nixpkgs.lib.genAttrs allSystems (
        system: treefmt-nix.lib.evalModule nixpkgs.legacyPackages.${system} ./treefmt.nix
      );

      # features.nix's raw registry: mkProfile and tiers both come from
      # mkConfigsLib below (the one, single definition), but the
      # platform-filtering check further down needs the registry itself to
      # layer a synthetic entry onto for its own test.
      features = import ./modules/features.nix;
      toolCatalog = import ./modules/tool-catalog.nix;

      # ── Docs generation ────────────────────────────────────────────────────
      # Realized package identities (p.pname or p.name) across every already-
      # built home/darwin/nixos config: reuses the actual mkProfile composition
      # rather than statically re-scanning modules/features/*.nix, so it also
      # catches packages home-manager's own program modules inject implicitly
      # (e.g. programs.git.delta.enable -> the delta package, with no
      # home.packages entry anywhere in this repo). Stays here rather than
      # moving into lib/tool-catalog-drift.nix below: it depends on `self`,
      # and the nmt harness (tests/nmt/harness.nix) needs this same list
      # independently for its own package-scrubbing logic, so this is the one
      # shared computation both consumers read.
      installedPackageNames =
        let
          pkgIdent = p: p.pname or p.name;
          homePkgLists = map (cfg: cfg.config.home.packages) (builtins.attrValues self.homeConfigurations);
          darwinPkgLists = map (cfg: cfg.config.home-manager.users.${user.username}.home.packages) (
            builtins.attrValues self.darwinConfigurations
          );
          # Same shape as darwin: nixosSystem also nests Home Manager under
          # home-manager.users.<username>, not home.packages directly.
          nixosPkgLists = map (cfg: cfg.config.home-manager.users.${user.username}.home.packages) (
            builtins.attrValues self.nixosConfigurations
          );
        in
        nixpkgs.lib.unique (
          map pkgIdent (nixpkgs.lib.flatten (homePkgLists ++ darwinPkgLists ++ nixosPkgLists))
        );

      # lib/tool-catalog-drift.nix (extracted from here): the actual
      # bidirectional comparison against modules/tool-catalog.nix, collapsed
      # from four intermediate bindings into one call.
      docsCatalogValid = import ./lib/tool-catalog-drift.nix {
        inherit (nixpkgs) lib;
        inherit toolCatalog installedPackageNames;
      };

      docsGenerated =
        (import ./modules/docs-gen.nix {
          inherit (nixpkgs) lib;
          inherit (systemsLib) mkHomeConfigName;
          linuxArches = systemsLib.linuxSystems;
        })
          {
            inherit tiers toolCatalog;
            darwinConfigNames = builtins.attrNames self.darwinConfigurations;
          };

      # ── mkConfigs ────────────────────────────────────────────────────────────
      # The pure, consumable entry point: see lib/mkConfigs.nix for the schema
      # and per-kind builders (it in turn imports lib/mkProfile.nix for the
      # compositor and the tier registry -- neither is defined here
      # anymore). This repo's own homeConfigurations/darwinConfigurations
      # further down are built through it too (see "This repo's own configs"
      # below): the real proof it works standalone is this repo depending on
      # it for its own real configs, not a special-cased internal path that
      # merely looks similar. No --impure anywhere in this file anymore:
      # identity is a placeholder literal, and extraModulePaths/
      # extraSystemModulePaths/hardwareModule are empty by default, so
      # nothing here ever touches an out-of-flake path.
      mkConfigsLib = import ./lib/mkConfigs.nix {
        inherit (nixpkgs) lib;
        systems = systemsLib;
        sopsNixModule = sops-nix.homeManagerModules.sops;
        caretModule = caret.homeManagerModules.default;
        macAppUtilModules = {
          darwin = mac-app-util.darwinModules.default;
          homeManager = mac-app-util.homeManagerModules.default;
        };
        nixHomebrewModule = nix-homebrew.darwinModules.nix-homebrew;
        featureInputModules.nix-index = [ nix-index-database.homeModules.nix-index ];
        rev = self.rev or null;
      };
      inherit (mkConfigsLib) mkProfile tiers;

      # ── Test harness (nmt) ───────────────────────────────────────────────────
      # See tests/nmt/harness.nix for the harness itself: scrubbed,
      # build-free module composition plus the nmt test-runner wiring. Only
      # testUser and mkNmtTests cross back into this file; the rest
      # (nmtSrc, scrubDerivation, mustStayReal, mkScrubbedPkgs,
      # hmInputFor/hmModulesFor/hmLibFor, mkNmtModules itself) stays internal
      # to the harness -- mkNmtModules is only ever called from mkNmtTests.
      nmtHarness = import ./tests/nmt/harness.nix {
        inherit
          nixpkgs
          home-manager
          nmt
          pkgsFor
          mkProfile
          installedPackageNames
          userBase
          ;
        inherit (mkConfigsLib) mkUser;
      };
      inherit (nmtHarness) testUser mkNmtTests;

      # ── This repo's own configs, through mkConfigs ───────────────────────────
      # This repo is the first real caller of its own lib.mkConfigs, not a
      # special-cased internal path: the matrix generation below (tier x gui
      # x arch for home, the two darwin arches) is this repo's own
      # convenience for dogfooding every combination, kept exactly as before;
      # what changed is that the resulting configs attrset is handed to the
      # same mkConfigs everyone else calls, instead of built by a separate,
      # parallel mkHomeConfig/mkDarwinConfig.
      #
      homeConfigsAttrs = builtins.listToAttrs (
        nixpkgs.lib.concatMap (
          tierName:
          nixpkgs.lib.concatMap
            (
              withGui:
              map (arch: {
                name = systemsLib.mkHomeConfigName tierName withGui arch;
                value = {
                  tier = tierName;
                  inherit withGui;
                  system = arch;
                };
              }) systemsLib.linuxSystems
            )
            [
              false
              true
            ]
        ) (builtins.attrNames tiers)
      );

      # Darwin always includes GUI: nix-darwin implies a graphical macOS
      # environment, and it's always the `full` tier -- a headless or minimal
      # Mac isn't a real use case this repo targets. mkConfigs's own darwin
      # kind already defaults to this; the entries below only need `system`.
      darwinConfigsAttrs = {
        "full-darwin" = {
          system = "aarch64-darwin";
        };
      };

      # Ships build-verified only: there's no NixOS hardware in this
      # loop to run a real `nixos-rebuild switch` end to end. hardwareModule
      # points at a synthetic fixture (sibling to the nmt fixtures) with just
      # enough (fileSystems."/", a grub device) for system.build.toplevel to
      # evaluate and build; it is never meant to boot anything. A real
      # consumer calling lib.mkConfigs points hardwareModule at their own
      # machine's real hardware-configuration.nix instead. toString, not a
      # bare path, matching extraModulePaths' own string convention -- this
      # one happens to live in-repo, but the mechanism has to work for an
      # out-of-repo, impure path too.
      nixosHardwareStub = toString ./tests/fixtures/nixos-hardware-stub.nix;
      nixosConfigsAttrs = {
        "full-nixos" = {
          system = "x86_64-linux";
          hardwareModule = nixosHardwareStub;
        };
        "full-nixos-aarch64" = {
          system = "aarch64-linux";
          hardwareModule = nixosHardwareStub;
        };
      };

      thisRepoConfigs = mkConfigsLib.mkConfigs {
        identity = {
          inherit (userBase)
            username
            name
            email
            github
            ;
        };
        configs = {
          home = homeConfigsAttrs;
          darwin = darwinConfigsAttrs;
          nixos = nixosConfigsAttrs;
        };
        features = {
          extra = userBase.extraFeatures or [ ];
          exclude = userBase.excludeFeatures or [ ];
          extraModulePaths = userBase.extraModulePaths or [ ];
          extraSystemModulePaths = userBase.extraSystemModulePaths or [ ];
        };
      };
    in
    {
      # ── lib ──────────────────────────────────────────────────────────────────
      # The consumable entry point: a flake input elsewhere calls
      # `nix-atelier.lib.mkConfigs { ... }`. See lib/mkConfigs.nix.
      lib = {
        inherit (mkConfigsLib) mkConfigs;
      };

      # ── templates ────────────────────────────────────────────────────────────
      # `nix flake init -t github:cdprice02/nix-atelier` scaffolds a ~15-line
      # consumer flake.nix that already calls lib.mkConfigs, replacing fork-
      # and-edit entirely. See templates/default/flake.nix; kept in
      # sync with the real schema by the template-default check below.
      templates.default = {
        path = ./templates/default;
        description = "A minimal flake.nix calling nix-atelier's lib.mkConfigs";
        welcomeText = ''
          Edit flake.nix: fill in your identity and at least one config.
          Then `nix flake check`, and apply with `home-manager switch --flake .#<name>`
          (or `sudo darwin-rebuild switch --flake .#<name>` for a darwin config).
          See README.md for more.
        '';
      };

      # ── homeConfigurations ──────────────────────────────────────────────────
      # Bootstrap: nix run home-manager -- switch --flake ~/.nix-atelier#<name>
      # After first apply: home-manager switch --flake ~/.nix-atelier#<name>
      #
      # Generated from tiers x {gui,no-gui} x {x86_64,aarch64}: adding a tier or
      # a feature never means adding a name here.
      inherit (thisRepoConfigs) homeConfigurations;

      # ── darwinConfigurations ────────────────────────────────────────────────
      # Bootstrap: sudo darwin-rebuild switch --flake ~/.nix-atelier#<name>
      inherit (thisRepoConfigs) darwinConfigurations;

      # ── nixosConfigurations ─────────────────────────────────────────────────
      # Build-verified only: see nixosConfigsAttrs above for why. No
      # bootstrap command here the way homeConfigurations/darwinConfigurations
      # have one -- full-nixos/full-nixos-aarch64 build against a synthetic
      # hardware fixture and were never meant to run `nixos-rebuild switch`
      # anywhere real.
      inherit (thisRepoConfigs) nixosConfigurations;

      # ── devShells ────────────────────────────────────────────────────────────
      # `nix develop`: the treefmt wrapper (nixfmt + statix + deadnix
      # + mdformat, see treefmt.nix) plus pre-commit, matching
      # .pre-commit-config.yaml's single treefmt hook.
      devShells = nixpkgs.lib.genAttrs allSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = pkgs.mkShell {
            packages = [
              treefmtEval.${system}.config.build.wrapper
              pkgs.pre-commit
            ];
          };
        }
      );

      # ── formatter ────────────────────────────────────────────────────────────
      # `nix fmt`: the treefmt wrapper, matching .pre-commit-config.yaml and
      # the formatting entry in `checks` below so all three (editor,
      # pre-commit, CI) agree.
      formatter = nixpkgs.lib.genAttrs allSystems (system: treefmtEval.${system}.config.build.wrapper);

      # ── packages ─────────────────────────────────────────────────────────────
      # Buildable outputs of docsGenerated, for `just docs` to copy over the
      # committed docs/*.md. docsGenerated's content is pure Nix data (no
      # platform-dependent logic), but `pkgs.writeText` still needs a matching-
      # platform builder to realize it: unlike the eval-only `checks` output,
      # this needs the full system list (same as devShells/formatter) so
      # `just docs` builds natively wherever it's run, darwin included.
      packages = nixpkgs.lib.genAttrs allSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          docs-profiles-md = pkgs.writeText "profiles.md" docsGenerated.profilesMd;
          docs-tools-md = pkgs.writeText "tools.md" docsGenerated.toolsMd;
        }
      );

      # ── checks ───────────────────────────────────────────────────────────────
      # The Nix-specific verification: nmt's assertion-level checks (rendered
      # content, GUI/headless, excludeFeatures/extraModulePaths composability,
      # per-platform feature filtering), generated-docs drift, and formatting
      # (treefmt.nix). Uniform across every system in `allSystems` -- no
      # per-platform gap, because nothing in here builds a real profile
      # closure; `build-linux`/`build-darwin` are the only things that do.
      # This is what makes a real closure build unnecessary for everyday
      # `just check` and CI's per-PR gate, on every system, not just Linux.
      checks = nixpkgs.lib.genAttrs allSystems (
        system:
        let
          pkgs = pkgsFor system;
          # nmt's own `build` attrset already includes an `all` aggregate
          # (build.all), which surfaces here as nmt-all: a single check that
          # depends on every individual nmt test.
          nmtBuild =
            (mkNmtTests {
              inherit system;
              tests = import ./tests/nmt { inherit system; };
            }).build;

          # GUI variant: same harness, withGui = true instead of the default's
          # false. See tests/nmt/gui.nix and its negative counterpart
          # tests/nmt/gui-absent.nix (which runs in the default instance above,
          # no override needed there).
          guiNmtBuild =
            (mkNmtTests {
              inherit system;
              withGui = true;
              tests = import ./tests/nmt/gui.nix {
                inherit system;
                inherit (nixpkgs) lib;
              };
            }).build;

          # Composition variant: excludeFeatures and extraModulePaths together,
          # proving both actually take effect rather than merely evaluating.
          # toString on the fixture path resolves it the same way a real
          # extraModulePaths string entry would (see mkProfile's own comment on
          # userData/featuresOverride) -- no impurity, since the fixture lives
          # inside this flake's own source tree.
          compositionNmtBuild =
            (mkNmtTests {
              inherit system;
              userDataOverrides = {
                excludeFeatures = [ "tmux" ];
                extraModulePaths = [ (toString ./tests/nmt/fixtures/private-identity.nix) ];
              };
              tests = import ./tests/nmt/composition.nix;
            }).build;

          # Machine-integration variant: layers in
          # fixtures/machine-integration.nix, the same extraModulePaths
          # mechanism a real private machine module uses, to give
          # atelier.nativeInstallers/configRepos/submodules (empty and
          # therefore inert under every other instance's default fixture)
          # something real to render and assert on.
          machineIntegrationNmtBuild =
            (mkNmtTests {
              inherit system;
              userDataOverrides = {
                extraModulePaths = [ (toString ./tests/nmt/fixtures/machine-integration.nix) ];
              };
              tests = import ./tests/nmt/machine-integration.nix { inherit system; };
            }).build;

          # minimal-tier variant: every other instance defaults to
          # tier = "full"; this is the only one that actually evaluates
          # tiers.minimal's empty feature list through the harness.
          minimalNmtBuild =
            (mkNmtTests {
              inherit system;
              tier = "minimal";
              tests = import ./tests/nmt/minimal.nix;
            }).build;

          # Pure eval-level check (not nmt: this is about which modules
          # mkProfile *selects*, not what a rendered tree contains) that an
          # `unsupported`-declared feature is actually dropped on its excluded
          # system and kept everywhere else. Uses featuresOverride rather than
          # a real features.nix entry: modules/features.nix has no feature
          # with a genuine `unsupported` list right now (qmk turned out to
          # build everywhere -- see that file's own comment), and adding a
          # throwaway one there would pollute the real `full` tier for every
          # user just to exercise this one code path.
          platformFilteringFixtureFeatures = features // {
            fixture-unsupported = {
              module = ./tests/nmt/fixtures/inert-feature.nix;
              unsupported = [ system ];
            };
          };
          platformFilteringOtherSystem =
            if system == "aarch64-linux" then "x86_64-linux" else "aarch64-linux";
          platformFilteringModsFor =
            testSystem:
            mkProfile {
              tier = "minimal";
              withGui = false;
              system = testSystem;
              userData = testUser // {
                extraFeatures = [ "fixture-unsupported" ];
              };
              featuresOverride = platformFilteringFixtureFeatures;
            };
          platformFilteringDroppedOnSelf =
            !(builtins.elem ./tests/nmt/fixtures/inert-feature.nix (platformFilteringModsFor system));
          platformFilteringKeptOnOther = builtins.elem ./tests/nmt/fixtures/inert-feature.nix (
            platformFilteringModsFor platformFilteringOtherSystem
          );

          # An optIn feature stays out of `full`, and features.extra brings in
          # both its own module and its input module (nix-index-database's,
          # which enables programs.nix-index on import, so it must never ride
          # along unselected). Evaluated on x86_64-linux whatever `system` is.
          optInIndexModule = nix-index-database.homeModules.nix-index;
          optInModsFor =
            tier: extraFeatures:
            mkProfile {
              inherit tier;
              withGui = false;
              system = "x86_64-linux";
              userData = testUser // {
                inherit extraFeatures;
              };
            };
          optInAbsentFromFull =
            !(builtins.elem "nix-index" tiers.full)
            && !(builtins.elem optInIndexModule (optInModsFor "full" [ ]));
          optInSelectedByExtra = builtins.elem optInIndexModule (optInModsFor "minimal" [ "nix-index" ]);
          optInCommaInstalled =
            builtins.any (p: nixpkgs.lib.hasPrefix "comma-with-db-" (p.name or ""))
              (mkConfigsLib.mkConfigs {
                identity = mkConfigsTestIdentity;
                configs.home.with-index = {
                  system = "x86_64-linux";
                  tier = "minimal";
                  features.extra = [ "nix-index" ];
                };
              }).homeConfigurations.with-index.config.home.packages;

          # mkConfigs proof, pure eval-level like the check above: no
          # real config gets built through here, this is entirely about the
          # schema and per-kind dispatch in lib/mkConfigs.nix.
          mkConfigsTestIdentity = {
            username = "testuser";
            name = "Test User";
            email = "test@example.com";
            github.user = "testuser";
          };

          # Valid input dispatches each kind to the right output attrset,
          # keyed by the name given: proves the configs.home/darwin/nixos
          # split actually wires through, without forcing a real build
          # (attrNames on a lib.mapAttrs result only needs the source
          # attrset's keys, not each mapped value).
          mkConfigsValid = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.home.test.system = "x86_64-linux";
            configs.darwin.test.system = "aarch64-darwin";
          };
          mkConfigsDispatchOk =
            (builtins.attrNames mkConfigsValid.homeConfigurations == [ "test" ])
            && (builtins.attrNames mkConfigsValid.darwinConfigurations == [ "test" ])
            && (mkConfigsValid.nixosConfigurations == { });

          # A misspelled field (here "tierr") must be rejected rather than
          # silently ignored -- the actual problem the typed schema set out to fix.
          # builtins.deepSeq forces the whole config tree: attrNames alone
          # would only force the outer configs.home attrset's keys, not each
          # named entry's own fields, and the module system's "option does
          # not exist" check fires when a submodule's fields are resolved,
          # not when its container's key set is.
          mkConfigsTypoRejected =
            !(builtins.tryEval (
              builtins.deepSeq (mkConfigsLib.evalConfig {
                identity = mkConfigsTestIdentity;
                configs.home.test = {
                  system = "x86_64-linux";
                  tierr = "full";
                };
              }) true
            )).success;

          # A field that belongs to a different kind (tier is a home-only
          # concept) must be rejected the same way on darwin, proving the
          # configs.home/.darwin/.nixos split actually prevents cross-kind
          # leakage rather than merely documenting an intent to.
          mkConfigsCrossKindRejected =
            !(builtins.tryEval (
              builtins.deepSeq (mkConfigsLib.evalConfig {
                identity = mkConfigsTestIdentity;
                configs.darwin.test = {
                  system = "aarch64-darwin";
                  tier = "full";
                };
              }) true
            )).success;

          # Per-config features: two home configs in one mkConfigs
          # call, only one excluding tmux via its own configs.home.<name>.
          # features.exclude, proving mkConfigs' userDataFor/systemModulesFor
          # actually concatenate call-level and per-config values instead of
          # every config in a call sharing one call-level-only feature set
          # (the gap this closes).
          perConfigFeaturesConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.home.with-tmux.system = "x86_64-linux";
            configs.home.without-tmux = {
              system = "x86_64-linux";
              features.exclude = [ "tmux" ];
            };
          };
          perConfigFeaturesWithTmuxOk =
            perConfigFeaturesConfigs.homeConfigurations.with-tmux.config.programs.tmux.enable;
          perConfigFeaturesWithoutTmuxOk =
            !perConfigFeaturesConfigs.homeConfigurations.without-tmux.config.programs.tmux.enable;

          # Per-config username: the override reaches home.username and
          # homeDirectory without the consumer fighting modules/core/home.nix's mkForce,
          # a sibling config keeps identity.username, and the darwin kind
          # keys its Home Manager user and system user by the override too.
          perConfigUsernameConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.home.default-user.system = "x86_64-linux";
            configs.home.other-user = {
              system = "x86_64-linux";
              username = "keeper";
            };
            configs.darwin.other-user = {
              system = "aarch64-darwin";
              username = "keeper";
            };
          };
          perConfigUsernameHome = perConfigUsernameConfigs.homeConfigurations.other-user.config.home;
          perConfigUsernameDefault = perConfigUsernameConfigs.homeConfigurations.default-user.config.home;
          perConfigUsernameDarwin = perConfigUsernameConfigs.darwinConfigurations.other-user.config;
          perConfigUsernameOverrideOk =
            perConfigUsernameHome.username == "keeper" && perConfigUsernameHome.homeDirectory == "/home/keeper";
          perConfigUsernameDefaultOk =
            perConfigUsernameDefault.username == "testuser"
            && perConfigUsernameDefault.homeDirectory == "/home/testuser";
          perConfigUsernameDarwinOk =
            builtins.attrNames perConfigUsernameDarwin.home-manager.users == [ "keeper" ]
            && perConfigUsernameDarwin.users.users.keeper.home == "/Users/keeper"
            && perConfigUsernameDarwin.system.primaryUser == "keeper";

          # systemConfig is a nix-darwin module merged after system/darwin.nix:
          # its cask must sit alongside the framework's brews rather than
          # replace them,
          # its system.defaults value must reach the evaluated system, and an
          # entry that leaves it unset must keep the framework defaults.
          systemConfigConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.darwin.with-system = {
              system = "aarch64-darwin";
              systemConfig = {
                homebrew.casks = [ "firefox" ];
                system.defaults.dock.tilesize = 64;
                networking.hostName = "consumer-host";
              };
            };
            configs.darwin.without-system.system = "aarch64-darwin";
          };
          systemConfigWith = systemConfigConfigs.darwinConfigurations.with-system.config;
          systemConfigWithout = systemConfigConfigs.darwinConfigurations.without-system.config;
          caskNames = cfg: map (c: c.name) cfg.homebrew.casks;
          systemConfigOk =
            builtins.elem "firefox" (caskNames systemConfigWith)
            && builtins.elem "coreutils" (map (b: b.name) systemConfigWith.homebrew.brews)
            && systemConfigWith.system.defaults.trackpad.Clicking
            && systemConfigWith.system.defaults.dock.tilesize == 64
            && systemConfigWith.networking.hostName == "consumer-host"
            && !(builtins.elem "firefox" (caskNames systemConfigWithout))
            && systemConfigWithout.system.defaults.trackpad.Clicking
            && systemConfigWithout.system.defaults.dock.tilesize == null;

          # atelier.gui.defaultBrowser is one Home Manager option per Config:
          # darwin's system adapter installs the choice's cask plus Chrome and
          # sets `defaultbrowser`'s guard from it; Linux GUI falls back per
          # arch (google-chrome is x86_64-linux only). Values an OS cannot
          # install fail an assertion.
          defaultBrowserConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.darwin.browser-default.system = "aarch64-darwin";
            configs.darwin.browser-chrome = {
              system = "aarch64-darwin";
              extraConfig.atelier.gui.defaultBrowser = "chrome";
            };
            configs.darwin.browser-firefox = {
              system = "aarch64-darwin";
              extraConfig.atelier.gui.defaultBrowser = "firefox";
            };
            configs.darwin.browser-safari = {
              system = "aarch64-darwin";
              extraConfig.atelier.gui.defaultBrowser = "safari";
            };
            configs.home.browser-x86 = {
              system = "x86_64-linux";
              withGui = true;
              tier = "minimal";
            };
            configs.darwin.browser-bad = {
              system = "aarch64-darwin";
              extraConfig.atelier.gui.defaultBrowser = "chromium";
            };
            configs.home.browser-x86-chromium = {
              system = "x86_64-linux";
              withGui = true;
              tier = "minimal";
              extraConfig.atelier.gui.defaultBrowser = "chromium";
            };
            configs.home.browser-arm-chrome = {
              system = "aarch64-linux";
              withGui = true;
              tier = "minimal";
              extraConfig.atelier.gui.defaultBrowser = "chrome";
            };
            configs.home.browser-headless = {
              system = "x86_64-linux";
              tier = "minimal";
            };
            configs.home.browser-arm = {
              system = "aarch64-linux";
              withGui = true;
              tier = "minimal";
            };
          };
          browserDarwin = name: defaultBrowserConfigs.darwinConfigurations.${name}.config;
          browserDarwinHm = name: (browserDarwin name).home-manager.users.${mkConfigsTestIdentity.username};
          # An unavailable browser is an assertion, which throws when the
          # activation package or system closure is forced.
          builds = drv: (builtins.tryEval drv.drvPath).success;
          browserActivation = name: (browserDarwin name).system.activationScripts.postActivation.text;
          browserLinux = name: defaultBrowserConfigs.homeConfigurations.${name}.config;
          browserPkgNames = name: map (p: p.pname or p.name) (browserLinux name).home.packages;
          browserHandler =
            name: (browserLinux name).xdg.mimeApps.defaultApplications."x-scheme-handler/https";
          defaultBrowserOk =
            builtins.elem "bitwarden" (caskNames (browserDarwin "browser-default"))
            && builtins.elem "bitwarden-desktop" (browserPkgNames "browser-x86")
            && builtins.elem "bitwarden-desktop" (browserPkgNames "browser-arm")
            && !(builtins.elem "bitwarden-desktop" (browserPkgNames "browser-headless"))
            && builtins.elem "duckduckgo" (caskNames (browserDarwin "browser-default"))
            && builtins.elem "google-chrome" (caskNames (browserDarwin "browser-default"))
            && builtins.elem "defaultbrowser" (map (b: b.name) (browserDarwin "browser-default").homebrew.brews)
            && (browserDarwinHm "browser-default").atelier.gui.defaultBrowser == "duckduckgo"
            && (browserDarwinHm "browser-chrome").atelier.gui.defaultBrowser == "chrome"
            && nixpkgs.lib.hasInfix " browser \\\n" (browserActivation "browser-default")
            && nixpkgs.lib.hasInfix " chrome \\\n" (browserActivation "browser-chrome")
            && nixpkgs.lib.hasInfix " firefox \\\n" (browserActivation "browser-firefox")
            && nixpkgs.lib.hasInfix " safari \\\n" (browserActivation "browser-safari")
            && builtins.elem "firefox" (caskNames (browserDarwin "browser-firefox"))
            && builds (browserDarwin "browser-default").system.build.toplevel
            && !(builds (browserDarwin "browser-bad").system.build.toplevel)
            && builds (browserLinux "browser-x86").home.activationPackage
            && !(builds (browserLinux "browser-arm-chrome").home.activationPackage)
            && browserHandler "browser-x86-chromium" == [ "chromium-browser.desktop" ]
            && !(builtins.elem "duckduckgo" (caskNames (browserDarwin "browser-chrome")))
            && builtins.elem "google-chrome" (caskNames (browserDarwin "browser-chrome"))
            && builtins.elem "google-chrome" (browserPkgNames "browser-x86")
            && browserHandler "browser-x86" == [ "google-chrome.desktop" ]
            && builtins.elem "chromium" (browserPkgNames "browser-arm")
            && !(builtins.elem "google-chrome" (browserPkgNames "browser-arm"))
            && browserHandler "browser-arm" == [ "chromium-browser.desktop" ];

          # extraSystemModulePaths extends system/darwin.nix or
          # system/nixos.nix, so only systemModulesFor (darwin/nixos) reads
          # it: a configs.home entry setting it must be a real schema error,
          # not accepted-and-ignored. The same cross-kind rule
          # mkConfigsCrossKindRejected above asserts for `tier` on darwin,
          # in the other direction -- v3.1.0 shipped this field reachable on
          # configs.home, where it silently did nothing.
          perConfigFeaturesHomeRejectsSystemPaths =
            !(builtins.tryEval (
              builtins.deepSeq (mkConfigsLib.evalConfig {
                identity = mkConfigsTestIdentity;
                configs.home.test = {
                  system = "x86_64-linux";
                  features.extraSystemModulePaths = [ "/does/not/exist.nix" ];
                };
              }) true
            )).success;
          # The same field on a darwin entry is genuinely load-bearing, so it
          # must still be accepted there: this half keeps the fix above from
          # "passing" by rejecting the field everywhere.
          perConfigFeaturesDarwinAcceptsSystemPaths =
            (builtins.tryEval (
              builtins.deepSeq (mkConfigsLib.evalConfig {
                identity = mkConfigsTestIdentity;
                configs.darwin.test = {
                  system = "aarch64-darwin";
                  features.extraSystemModulePaths = [ "/does/not/exist.nix" ];
                };
              }) true
            )).success;

          # tailscale: a feature with a system-level half. darwin gets the
          # cask and NixOS the service, both dropped by features.exclude; a
          # standalone Home Manager config installs nothing; the minimal tier
          # selects no system modules at all.
          tailscaleConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.darwin.on.system = "aarch64-darwin";
            configs.darwin.off = {
              system = "aarch64-darwin";
              features.exclude = [ "tailscale" ];
            };
            configs.nixos.on = {
              system = "x86_64-linux";
              hardwareModule = nixosHardwareStub;
            };
            configs.nixos.off = {
              system = "x86_64-linux";
              hardwareModule = nixosHardwareStub;
              features.exclude = [ "tailscale" ];
            };
            configs.home.on.system = "x86_64-linux";
          };
          # nix-darwin normalizes each cask to a submodule with a `name`.
          tailscaleCaskNames =
            name: map (c: c.name) tailscaleConfigs.darwinConfigurations.${name}.config.homebrew.casks;
          tailscaleDarwinOn = builtins.elem "tailscale-app" (tailscaleCaskNames "on");
          tailscaleDarwinExcluded = !(builtins.elem "tailscale-app" (tailscaleCaskNames "off"));
          tailscaleNixosOn = tailscaleConfigs.nixosConfigurations.on.config.services.tailscale.enable;
          tailscaleNixosExcluded = !tailscaleConfigs.nixosConfigurations.off.config.services.tailscale.enable;
          tailscaleHomeNoop =
            !(builtins.any (
              p: nixpkgs.lib.hasPrefix "tailscale" (p.pname or p.name or "")
            ) tailscaleConfigs.homeConfigurations.on.config.home.packages);
          tailscaleMinimalAbsent =
            builtins.all
              (
                kind:
                mkConfigsLib.mkSystemModules {
                  inherit kind;
                  tier = "minimal";
                  system = "x86_64-linux";
                  userData = testUser;
                } == [ ]
              )
              [
                "darwin"
                "nixos"
              ];

          # templates/default/flake.nix stays honest against schema
          # drift: called directly here, the same way a real consumer's
          # flake.nix would (nix-atelier = self simulates the real flake
          # input), no nix flake init round-trip needed to catch a stale
          # field name.
          templateOutputs = (import ./templates/default/flake.nix).outputs {
            self = ./templates/default;
            nix-atelier = self;
          };
          templateDispatchOk =
            builtins.attrNames templateOutputs.homeConfigurations == [
              "full"
              "work"
            ];

          # The template's `work` config wires machines/work.nix through
          # extraConfig.imports, the path a consumer's own machine module
          # takes, so evaluating it proves the module, not just its syntax.
          templateWorkConfig = templateOutputs.homeConfigurations.work.config;
          templateWorkHasPackage =
            name: builtins.any (p: (p.pname or p.name or "") == name) templateWorkConfig.home.packages;
          templateWorkGit = templateWorkConfig.programs.git.settings.user;
          templateWorkOk =
            (templateWorkHasPackage "hello")
            &&
              (templateWorkConfig.home.sessionVariables.MY_WORK_ONLY_VAR or null) == "some-machine-specific-value"
            && (templateWorkGit.name or null) == "Your Work Name"
            && (templateWorkGit.email or null) == "you@work.example.com";

          # atelier.env.caBundle: the default must keep today's exports
          # (Debian path on Linux, none on darwin), and setting it must
          # reach every variable that points tools at the bundle.
          caBundleVars = [
            "SSL_CERT_FILE"
            "NIX_SSL_CERT_FILE"
            "REQUESTS_CA_BUNDLE"
            "NODE_EXTRA_CA_CERTS"
          ];
          mkCaBundleVars =
            system: extra:
            (mkConfigsLib.mkConfigs {
              identity = mkConfigsTestIdentity;
              configs.home.ca-bundle-check = {
                inherit system;
                extraConfig = extra;
              };
            }).homeConfigurations.ca-bundle-check.config.home.sessionVariables;
          caBundleDefaultLinux = mkCaBundleVars "x86_64-linux" { };
          caBundleDefaultDarwin = mkCaBundleVars "aarch64-darwin" { };
          caBundleCustom = "/etc/pki/tls/certs/ca-bundle.crt";
          caBundleSetLinux = mkCaBundleVars "x86_64-linux" { atelier.env.caBundle = caBundleCustom; };
          caBundleOk =
            builtins.all (v: caBundleDefaultLinux.${v} == "/etc/ssl/certs/ca-certificates.crt") caBundleVars
            && builtins.all (v: !(caBundleDefaultDarwin ? ${v})) caBundleVars
            && builtins.all (v: caBundleSetLinux.${v} == caBundleCustom) caBundleVars;

          # modules/secrets-sops.nix coverage: no fixture, test, or CI
          # path had ever set atelier.sops.file, so the module was
          # unreachable code as far as CI was concerned. A pure eval-level
          # check, not nmt: sops-nix's actual secret decryption is a
          # real-activation-time concern (on darwin it runs via a launchd
          # agent, invisible to nmt's build-free rendering entirely), but
          # secrets-sops.nix's own job -- translating atelier.sops.file/
          # .secrets into the right sops.* options -- is exactly an
          # eval-level concern, checkable directly against `.config.sops`.
          hasSubstr = needle: haystack: builtins.match ".*${needle}.*" haystack != null;
          secretsSopsHomeDir = "/home/testuser";
          secretsSopsFixtureFile = "/absolute/path/to/laptop.yaml";
          mkSecretsSopsHome =
            atelierSops:
            (mkConfigsLib.mkConfigs {
              identity = mkConfigsTestIdentity;
              configs.home.secrets-sops-check = {
                system = "x86_64-linux";
                extraConfig.atelier.sops = atelierSops;
              };
            }).homeConfigurations.secrets-sops-check.config;
          mkSecretsSopsEval = atelierSops: (mkSecretsSopsHome atelierSops).sops;

          # On: file set, one secret left at the default mode (file) and one
          # opted in to export.
          secretsSopsOnHome = mkSecretsSopsHome {
            file = secretsSopsFixtureFile;
            secrets = {
              GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
              CONTEXT7_API_KEY = { };
            };
          };
          secretsSopsOn = secretsSopsOnHome.sops;
          secretsSopsOnEnv = secretsSopsOn.templates."secrets-env".content;
          secretsSopsOnOk =
            secretsSopsOn.age.keyFile == "${secretsSopsHomeDir}/.config/sops/age/keys.txt"
            && !secretsSopsOn.validateSopsFiles
            && secretsSopsOn.defaultSopsFile == secretsSopsFixtureFile
            &&
              (builtins.attrNames secretsSopsOn.secrets) == [
                "CONTEXT7_API_KEY"
                "GITHUB_PERSONAL_ACCESS_TOKEN"
              ]
            && secretsSopsOn.templates."secrets-env".path == "${secretsSopsHomeDir}/.config/secrets/env"
            && secretsSopsOn.templates."secrets-env".mode == "0400"
            && hasSubstr "export GITHUB_PERSONAL_ACCESS_TOKEN=" secretsSopsOnEnv
            && !(hasSubstr "CONTEXT7_API_KEY" secretsSopsOnEnv)
            &&
              secretsSopsOnHome.atelier.sops.secrets.CONTEXT7_API_KEY.path
              == "${secretsSopsOn.defaultSymlinkPath}/CONTEXT7_API_KEY"
            &&
              secretsSopsOnHome.atelier.sops.secrets.GITHUB_PERSONAL_ACCESS_TOKEN.path
              == secretsSopsOn.secrets.GITHUB_PERSONAL_ACCESS_TOKEN.path;

          secretsSopsFileOnly = mkSecretsSopsEval {
            file = secretsSopsFixtureFile;
            secrets.CONTEXT7_API_KEY = { };
          };
          secretsSopsFileOnlyOk =
            builtins.attrNames secretsSopsFileOnly.secrets == [ "CONTEXT7_API_KEY" ]
            && secretsSopsFileOnly.templates."secrets-env".content == "";

          # Off: file unset (the module's actual on/off switch), same as
          # every real config's default. sops.secrets should be untouched by
          # this module -- not merely "empty because nothing else set it",
          # but genuinely never assigned by secrets-sops.nix's own mkIf.
          # defaultSopsFile itself isn't checked here: sops-nix declares it
          # with no default, so *evaluating* the option's value (not merely
          # `?`-testing its presence, which is always true for a declared
          # option) throws when nothing has set it -- itself confirmation
          # this module leaves it alone when atelier.sops.file is unset.
          secretsSopsOff = mkSecretsSopsEval { };
          secretsSopsOffOk = secretsSopsOff.secrets == { };

          # Off, but with secrets *also* declared: proves the deliberate,
          # non-throwing design (file's presence, not secrets' non-emptiness,
          # is the on/off switch -- a real, load-bearing decision, not an
          # oversight) rather than merely re-testing the same default state
          # secretsSopsOff already covers.
          secretsSopsOffWithSecretsDeclared = mkSecretsSopsEval {
            secrets.GITHUB_PERSONAL_ACCESS_TOKEN = { };
          };
          secretsSopsOffWithSecretsDeclaredOk = secretsSopsOffWithSecretsDeclared.secrets == { };

          # userSystemd = false (#210): activation runs sops-nix's install
          # script directly instead of restarting its user service, Home
          # Manager's own systemd steps are off, and secrets mount under
          # $XDG_STATE_HOME. The default (true) leaves all of that to
          # sops-nix and Home Manager.
          mkSecretsSopsConfig =
            userSystemd:
            (mkConfigsLib.mkConfigs {
              identity = mkConfigsTestIdentity;
              configs.home.secrets-sops-systemd-check = {
                system = "x86_64-linux";
                extraConfig.atelier.sops = {
                  file = secretsSopsFixtureFile;
                  secrets.GITHUB_PERSONAL_ACCESS_TOKEN = { };
                  inherit userSystemd;
                };
              };
            }).homeConfigurations.secrets-sops-systemd-check.config;
          secretsSopsNoSystemd = mkSecretsSopsConfig false;
          secretsSopsWithSystemd = mkSecretsSopsConfig true;
          secretsSopsNoSystemdOk =
            !(hasSubstr "systemctl" secretsSopsNoSystemd.home.activation.sops-nix.data)
            && hasSubstr "run " secretsSopsNoSystemd.home.activation.sops-nix.data
            && builtins.elem "writeBoundary" secretsSopsNoSystemd.home.activation.sops-nix.after
            && secretsSopsNoSystemd.home.activation.reloadSystemd.data == ""
            && !secretsSopsNoSystemd.systemd.user.startServices
            &&
              secretsSopsNoSystemd.sops.defaultSecretsMountPoint
              == "${secretsSopsHomeDir}/.local/state/sops-nix/secrets.d"
            && hasSubstr "systemctl" secretsSopsWithSystemd.home.activation.sops-nix.data
            && secretsSopsWithSystemd.home.activation.reloadSystemd.data != ""
            && secretsSopsWithSystemd.sops.defaultSecretsMountPoint == "%r/secrets.d";

          # The checks above only read option values, which never force the
          # sops-install-secrets derivation. Forcing its drvPath catches a
          # sops-nix input whose Go builder this system's nixpkgs lacks (an
          # eval error). It is not built: a Go build under aarch64-linux's
          # emulation overruns the CI job timeout.
          sopsInstallSecrets =
            (mkConfigsLib.mkConfigs {
              identity = mkConfigsTestIdentity;
              configs.home.sops-package-check = {
                inherit system;
                extraConfig.atelier.sops.file = secretsSopsFixtureFile;
              };
            }).homeConfigurations.sops-package-check.config.sops.package;
        in
        (nixpkgs.lib.mapAttrs' (name: drv: {
          name = "nmt-${name}";
          value = drv;
        }) nmtBuild)
        // (nixpkgs.lib.mapAttrs' (name: drv: {
          name = "nmt-gui-${name}";
          value = drv;
        }) guiNmtBuild)
        // (nixpkgs.lib.mapAttrs' (name: drv: {
          name = "nmt-composition-${name}";
          value = drv;
        }) compositionNmtBuild)
        // (nixpkgs.lib.mapAttrs' (name: drv: {
          name = "nmt-machine-${name}";
          value = drv;
        }) machineIntegrationNmtBuild)
        // (nixpkgs.lib.mapAttrs' (name: drv: {
          name = "nmt-minimal-${name}";
          value = drv;
        }) minimalNmtBuild)
        // {
          # assert docsCatalogValid forces the bidirectional catalog check
          # (see above) before this even attempts the diff, so a catalog
          # drift and a docs-content drift fail with distinct messages.
          docs-drift =
            assert docsCatalogValid;
            pkgs.runCommand "check-docs-drift" { } ''
              if ! diff -u ${./docs/profiles.md} ${pkgs.writeText "profiles.md" docsGenerated.profilesMd}; then
                echo "docs/profiles.md is out of date: run 'just docs' and commit the result"
                exit 1
              fi
              if ! diff -u ${./docs/tools.md} ${pkgs.writeText "tools.md" docsGenerated.toolsMd}; then
                echo "docs/tools.md is out of date: run 'just docs' and commit the result"
                exit 1
              fi
              touch $out
            '';

          feature-platform-filtering =
            if platformFilteringDroppedOnSelf && platformFilteringKeptOnOther then
              pkgs.runCommand "check-feature-platform-filtering" { } "touch $out"
            else
              throw ''
                feature-platform-filtering: a feature declared unsupported on
                ${system} should be dropped from that system's module list and
                kept on every other system (droppedOnSelf=${builtins.toJSON platformFilteringDroppedOnSelf}
                keptOnOther=${builtins.toJSON platformFilteringKeptOnOther}).
              '';

          feature-opt-in =
            if optInAbsentFromFull && optInSelectedByExtra && optInCommaInstalled then
              pkgs.runCommand "check-feature-opt-in" { } "touch $out"
            else
              throw ''
                feature-opt-in: nix-index should be absent from `full` and
                selected by features.extra, with comma installed
                (absentFromFull=${builtins.toJSON optInAbsentFromFull}
                selectedByExtra=${builtins.toJSON optInSelectedByExtra}
                commaInstalled=${builtins.toJSON optInCommaInstalled}).
              '';

          mkconfigs-schema =
            if mkConfigsDispatchOk && mkConfigsTypoRejected && mkConfigsCrossKindRejected then
              pkgs.runCommand "check-mkconfigs-schema" { } "touch $out"
            else
              throw ''
                mkconfigs-schema: lib.mkConfigs's schema and dispatch aren't
                behaving as designed (dispatchOk=${builtins.toJSON mkConfigsDispatchOk}
                typoRejected=${builtins.toJSON mkConfigsTypoRejected}
                crossKindRejected=${builtins.toJSON mkConfigsCrossKindRejected}).
              '';

          mkconfigs-per-config-features =
            if
              perConfigFeaturesWithTmuxOk
              && perConfigFeaturesWithoutTmuxOk
              && perConfigFeaturesHomeRejectsSystemPaths
              && perConfigFeaturesDarwinAcceptsSystemPaths
            then
              pkgs.runCommand "check-mkconfigs-per-config-features" { } "touch $out"
            else
              throw ''
                mkconfigs-per-config-features: configs.<kind>.<name>.features
                isn't behaving as designed -- withTmux=${builtins.toJSON perConfigFeaturesWithTmuxOk}
                withoutTmux=${builtins.toJSON perConfigFeaturesWithoutTmuxOk}
                homeRejectsSystemPaths=${builtins.toJSON perConfigFeaturesHomeRejectsSystemPaths}
                darwinAcceptsSystemPaths=${builtins.toJSON perConfigFeaturesDarwinAcceptsSystemPaths}.
              '';

          feature-tailscale =
            if
              tailscaleDarwinOn
              && tailscaleDarwinExcluded
              && tailscaleNixosOn
              && tailscaleNixosExcluded
              && tailscaleHomeNoop
              && tailscaleMinimalAbsent
            then
              pkgs.runCommand "check-feature-tailscale" { } "touch $out"
            else
              throw ''
                feature-tailscale: tailscale isn't behaving as designed
                (darwinOn=${builtins.toJSON tailscaleDarwinOn}
                darwinExcluded=${builtins.toJSON tailscaleDarwinExcluded}
                nixosOn=${builtins.toJSON tailscaleNixosOn}
                nixosExcluded=${builtins.toJSON tailscaleNixosExcluded}
                homeNoop=${builtins.toJSON tailscaleHomeNoop}
                minimalAbsent=${builtins.toJSON tailscaleMinimalAbsent}).
              '';

          mkconfigs-per-config-username =
            if perConfigUsernameOverrideOk && perConfigUsernameDefaultOk && perConfigUsernameDarwinOk then
              pkgs.runCommand "check-mkconfigs-per-config-username" { } "touch $out"
            else
              throw ''
                mkconfigs-per-config-username: configs.<kind>.<name>.username
                isn't behaving as designed -- override=${builtins.toJSON perConfigUsernameOverrideOk}
                default=${builtins.toJSON perConfigUsernameDefaultOk}
                darwin=${builtins.toJSON perConfigUsernameDarwinOk}.
              '';

          mkconfigs-darwin-system-config =
            if systemConfigOk then
              pkgs.runCommand "check-mkconfigs-darwin-system-config" { } "touch $out"
            else
              throw ''
                mkconfigs-darwin-system-config: configs.darwin.<name>.systemConfig
                isn't reaching the nix-darwin config as designed.
              '';

          default-browser =
            if defaultBrowserOk then
              pkgs.runCommand "check-default-browser" { } "touch $out"
            else
              throw ''
                default-browser: atelier.gui.defaultBrowser isn't selecting
                casks, packages and the Linux per-arch fallback as designed.
              '';

          template-default =
            if templateDispatchOk then
              pkgs.runCommand "check-template-default" { } "touch $out"
            else
              throw ''
                template-default: templates/default/flake.nix no longer
                produces the expected homeConfigurations.full -- it has
                drifted from lib.mkConfigs's real schema.
              '';

          template-machine-module =
            if templateWorkOk then
              pkgs.runCommand "check-template-machine-module" { } "touch $out"
            else
              throw ''
                template-machine-module: templates/default's `work` config no
                longer gets what machines/work.nix sets (the hello package,
                MY_WORK_ONLY_VAR, the forced git identity override).
              '';

          ca-bundle =
            if caBundleOk then
              pkgs.runCommand "check-ca-bundle" { } "touch $out"
            else
              throw ''
                ca-bundle: atelier.env.caBundle no longer drives the CA bundle
                variables (Linux default, darwin default, or an override).
              '';

          secrets-sops =
            if
              secretsSopsOnOk
              && secretsSopsFileOnlyOk
              && secretsSopsOffOk
              && secretsSopsOffWithSecretsDeclaredOk
              && secretsSopsNoSystemdOk
            then
              pkgs.runCommand "check-secrets-sops" { } "touch $out"
            else
              throw ''
                secrets-sops: modules/secrets-sops.nix isn't translating
                atelier.sops.file/.secrets into sops.* the way it's supposed
                to (on=${builtins.toJSON secretsSopsOnOk}
                fileOnly=${builtins.toJSON secretsSopsFileOnlyOk}
                off=${builtins.toJSON secretsSopsOffOk}
                offWithSecretsDeclared=${builtins.toJSON secretsSopsOffWithSecretsDeclaredOk}
                noSystemd=${builtins.toJSON secretsSopsNoSystemdOk}).
              '';

          sops-install-secrets = pkgs.runCommand "check-sops-install-secrets-eval" { } ''
            # ${builtins.unsafeDiscardStringContext sopsInstallSecrets.drvPath}
            touch $out
          '';

          # The real generated script against a throwaway checkout: one case
          # per problem it must name, plus the clean case that must pass.
          atelier-doctor = import ./tests/doctor.nix { inherit pkgs; };

          # The sha256 contract of atelier.nativeInstallers, by running the
          # rendered activation scripts.
          native-installer-sha256 = import ./tests/native-installers.nix {
            inherit pkgs;
            activationFor =
              installers:
              (mkConfigsLib.mkConfigs {
                identity = mkConfigsTestIdentity;
                configs.home.native-installers = {
                  inherit system;
                  tier = "minimal";
                  extraConfig.atelier.nativeInstallers = installers;
                };
              }).homeConfigurations.native-installers.config.home.activation;
          };

          formatting = treefmtEval.${system}.config.build.check self;
        }
      );
    };
}
