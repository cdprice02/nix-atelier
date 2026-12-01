{
  description = "nix system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # darwinConfigurations pin a nixpkgs release branch instead of tracking
    # nixpkgs-unstable, for two independent reasons:
    #   1. nixpkgs-unstable dropped x86_64-darwin support (release notes:
    #      nixos.org/manual/nixpkgs/unstable/release-notes#x86_64-darwin-26.11).
    #   2. This is an Intel 2018 MacBook Pro capped at macOS 13 (Ventura,
    #      Darwin 22). nixpkgs 25.11-darwin and later bumped darwinMinVersion
    #      to 14.0: their binaries link against macOS 14's libc++ (e.g.
    #      std::pmr symbols) and abort under dyld on macOS 13. 25.05-darwin is
    #      the newest release still targeting macOS <=13 (darwinMinVersion
    #      11.3) AND still supporting x86_64-darwin, so it is the ceiling for
    #      this machine.
    # Tradeoff: 25.05 is past its upstream security-support window. The
    # binding constraint is the OS (can't upgrade a 2018 Intel Mac past
    # Ventura), not security recency: revisit only if the machine is replaced
    # or moved to NixOS. Crucially, BOTH reasons above are specific to
    # x86_64-darwin: aarch64-darwin (Apple Silicon) is a first-class platform
    # on nixpkgs-unstable AND runs current macOS, so it has neither problem.
    # This pin therefore applies to x86_64-darwin ONLY; aarch64-darwin tracks
    # the rolling nixpkgs/home-manager/nix-darwin inputs, same as Linux (the
    # arch split lives in lib/systems.nix). Every Linux/WSL2 profile also
    # stays on rolling nixpkgs-unstable above.
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-25.05-darwin";
    # nix-darwin enforces that its release branch and its nixpkgs input's
    # release branch correspond (master pairs with nixpkgs-unstable;
    # nix-darwin-YY.MM pairs with nixpkgs-YY.MM-darwin). We carry two, one per
    # darwin pair: nix-darwin (master) for aarch64-darwin, nix-darwin-x86
    # (25.05) for x86_64-darwin.
    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin-x86.url = "github:nix-darwin/nix-darwin/nix-darwin-25.05";
    nix-darwin-x86.inputs.nixpkgs.follows = "nixpkgs-darwin";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # x86_64-darwin builds against pinned nixpkgs-25.05-darwin, so it needs the
    # matching home-manager release branch. Home Manager's module code is
    # coupled to its nixpkgs release: the master branch's
    # `home-manager-applications` passes a bare "/Applications" string to
    # buildEnv, which the pinned nixpkgs release's stricter builder rejects
    # (it expects a list). Mirrors the nix-darwin release-correspondence
    # pairing above. Also lines up with home.stateVersion = "25.05".
    # (aarch64-darwin uses the rolling `home-manager` input above.)
    home-manager-darwin = {
      url = "github:nix-community/home-manager/release-25.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    # follows nixpkgs-darwin (not nixpkgs) so caret's trivial file-copy
    # derivation still builds on x86_64-darwin, which rolling nixpkgs-unstable
    # has dropped; this pins caret's nixpkgs for every system, but caret has
    # no real version dependency so that's harmless.
    # Backs the opt-in nix-index feature. Its Home Manager module builds from
    # Home Manager's own pkgs, so following nixpkgs costs nothing and keeps a
    # second nixpkgs out of the lock.
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    caret = {
      url = "github:cdprice02/caret";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    # Always imported, inert unless atelier.sops.file is set: see
    # modules/secrets-sops.nix. Two inputs, picked per system like the other
    # release pairs: current sops-nix needs go 1.26, which x86_64-darwin's
    # 25.05 pin (go 1.24) lacks, while rolling nixpkgs has removed the
    # buildGo125Module that the last compatible commit uses. Drop
    # sops-nix-darwin when x86_64-darwin moves off 25.05.
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix-darwin = {
      url = "github:Mic92/sops-nix/13616fff713a9f94055c66f15687ebdc17a335df";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    # x86_64-darwin's Nix daemon, outside its frozen 25.05 pair: 25.05 ships a
    # Nix series upstream no longer patches, and the daemon is the one root,
    # network-facing part of the system (docs/adr/0002). 2.31.x is the newest
    # series built on nixos-25.05, so it still runs on macOS 13. Its nixpkgs
    # is deliberately not followed, which keeps cache.nixos.org hits.
    nix-x86-darwin.url = "github:NixOS/nix/2.31.6";
    # Follows nixpkgs-darwin (not rolling nixpkgs), deliberately, on every
    # system including the three that aren't x86_64-darwin. The instinct is
    # "use rolling everywhere for the freshest formatter" -- checked
    # directly and that's not actually available: rolling nixpkgs-unstable
    # has dropped x86_64-darwin support entirely (`nixpkgs.legacyPackages.
    # x86_64-darwin` throws, matching the same platform-support cliff this
    # flake's own nixpkgs-darwin input comment already documents for every
    # other package). nixpkgs-darwin is a real, ordinary nixpkgs branch that
    # happens to also support x86_64-darwin -- its legacyPackages resolves
    # for every system this flake targets (confirmed directly), all
    # reporting the identical nixfmt-rfc-style 1.1.0, vs. rolling's 1.4.0
    # which differs materially in output. One pin, every system, genuinely
    # uniform formatting -- not the newest release, but consistency is the
    # actual goal here, and "newest" was never achievable for all four
    # systems at once regardless of which input is chosen.
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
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
      nixpkgs-darwin,
      nix-darwin,
      nix-darwin-x86,
      nix-x86-darwin,
      home-manager,
      home-manager-darwin,
      caret,
      nix-index-database,
      sops-nix,
      sops-nix-darwin,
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
      # Which of the two release pairs a system uses, and the resolved
      # pkgs/home-manager/nix-darwin for it: one cohesive unit (lib/systems.nix)
      # instead of half a dozen separate bindings, shared between this file's
      # own config construction below and lib/mkConfigs.nix. Fails
      # evaluation on a release-pair mismatch rather than
      # warning (HM's own home.enableNixpkgsReleaseCheck only warns, which is
      # easy to miss); update both inputs of the offending pair together
      # (`just update`, which never updates a single input).
      systemsLib = import ./lib/systems.nix {
        inherit
          nixpkgs
          nixpkgs-darwin
          home-manager
          home-manager-darwin
          nix-darwin
          nix-darwin-x86
          nix-x86-darwin
          ;
      };
      inherit (systemsLib)
        allSystems
        isX86Darwin
        pkgsFor
        ;

      # user is threaded into every module via specialArgs. mkUser lives in
      # lib/mkConfigs.nix rather than here: it has no real dependency
      # on this file beyond a source location, and the nmt harness's testUser
      # goes through the same derivation.
      user = mkConfigsLib.mkUser userBase;

      # Deliberately nixpkgs-darwin.legacyPackages on every system, not
      # pkgsFor (which would only route x86_64-darwin there and everything
      # else to rolling nixpkgs, reintroducing the version skew) and not
      # rolling nixpkgs.legacyPackages either (unavailable for x86_64-darwin
      # at all -- see the treefmt-nix flake input's own comment). One pin,
      # every system, so `nix fmt`'s output doesn't depend on which machine
      # ran it.
      treefmtEval = nixpkgs.lib.genAttrs allSystems (
        system: treefmt-nix.lib.evalModule nixpkgs-darwin.legacyPackages.${system} ./treefmt.nix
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
        sopsNixModuleFor =
          system:
          if systemsLib.isX86Darwin system then
            sops-nix-darwin.homeManagerModules.sops
          else
            sops-nix.homeManagerModules.sops;
        caretModule = caret.homeManagerModules.default;
        featureInputModules.nix-index = [ nix-index-database.homeModules.nix-index ];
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
          home-manager-darwin
          nmt
          isX86Darwin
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
          system = "x86_64-darwin";
        };
        "full-darwin-aarch64" = {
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
      # `nix develop`: the treefmt wrapper (nixfmt-rfc-style + statix + deadnix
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
          # pkgsFor, not mkPkgs: mkPkgs always imports the rolling nixpkgs, which
          # has dropped x86_64-darwin, so any darwin check evaluated through it
          # dies with "Nixpkgs 26.11 has dropped support for x86_64-darwin"
          # before it can run. pkgsFor routes that one system to the pinned
          # nixpkgs-darwin input. Latent while `checks` was Linux-only.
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
          # along unselected). Evaluated on x86_64-linux whatever `system` is:
          # x86_64-darwin is the one system the feature is unsupported on.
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
          # homeDirectory without the consumer fighting base.nix's mkForce,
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

          # atelier.gui.defaultBrowser: darwin installs the default's cask
          # plus Chrome and sets `defaultbrowser`'s guard from the option;
          # Linux GUI falls back per arch (google-chrome is x86_64-linux only).
          defaultBrowserConfigs = mkConfigsLib.mkConfigs {
            identity = mkConfigsTestIdentity;
            configs.darwin.browser-default.system = "aarch64-darwin";
            configs.darwin.browser-chrome = {
              system = "aarch64-darwin";
              systemConfig.atelier.gui.defaultBrowser = "chrome";
            };
            configs.home.browser-x86 = {
              system = "x86_64-linux";
              withGui = true;
              tier = "minimal";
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
            && (browserDarwin "browser-default").atelier.gui.defaultBrowser == "duckduckgo"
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
          # Newer nix-darwin normalizes each cask to a submodule with a
          # `name`; the pinned 25.05 keeps plain strings.
          tailscaleCaskNames =
            name: map (c: c.name or c) tailscaleConfigs.darwinConfigurations.${name}.config.homebrew.casks;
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
          # The template's configs are x86_64-linux, so always the rolling
          # release pair's option names, never 25.05's userName/userEmail.
          templateWorkGit = templateWorkConfig.programs.git.settings.user;
          templateWorkOk =
            (templateWorkHasPackage "hello")
            &&
              (templateWorkConfig.home.sessionVariables.MY_WORK_ONLY_VAR or null) == "some-machine-specific-value"
            && (templateWorkGit.name or null) == "Your Work Name"
            && (templateWorkGit.email or null) == "you@work.example.com";

          # modules/secrets-sops.nix coverage: no fixture, test, or CI
          # path had ever set atelier.sops.file, so the module was
          # unreachable code as far as CI was concerned. A pure eval-level
          # check, not nmt: sops-nix's actual secret decryption is a
          # real-activation-time concern (on darwin it runs via a launchd
          # agent, invisible to nmt's build-free rendering entirely), but
          # secrets-sops.nix's own job -- translating atelier.sops.file/
          # .secrets into the right sops.* options -- is exactly an
          # eval-level concern, checkable directly against `.config.sops`.
          secretsSopsHomeDir = "/home/testuser";
          secretsSopsFixtureFile = "/absolute/path/to/laptop.yaml";
          mkSecretsSopsEval =
            atelierSops:
            (mkConfigsLib.mkConfigs {
              identity = mkConfigsTestIdentity;
              configs.home.secrets-sops-check = {
                system = "x86_64-linux";
                extraConfig.atelier.sops = atelierSops;
              };
            }).homeConfigurations.secrets-sops-check.config.sops;

          # On: file set, two secret names declared.
          secretsSopsOn = mkSecretsSopsEval {
            file = secretsSopsFixtureFile;
            secrets = [
              "GITHUB_PERSONAL_ACCESS_TOKEN"
              "CONTEXT7_API_KEY"
            ];
          };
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
            &&
              (builtins.match ".*export GITHUB_PERSONAL_ACCESS_TOKEN=.*"
                secretsSopsOn.templates."secrets-env".content
              ) != null
            &&
              (builtins.match ".*export CONTEXT7_API_KEY=.*" secretsSopsOn.templates."secrets-env".content)
              != null;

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
            secrets = [ "GITHUB_PERSONAL_ACCESS_TOKEN" ];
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
                  secrets = [ "GITHUB_PERSONAL_ACCESS_TOKEN" ];
                  inherit userSystemd;
                };
              };
            }).homeConfigurations.secrets-sops-systemd-check.config;
          secretsSopsNoSystemd = mkSecretsSopsConfig false;
          secretsSopsWithSystemd = mkSecretsSopsConfig true;
          hasSubstr = needle: haystack: builtins.match ".*${needle}.*" haystack != null;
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
          # eval error). Only x86_64-darwin also builds it: a go.mod that
          # outruns its go (a build error) needs sops-nix pinned against an
          # older nixpkgs, which only sops-nix-darwin is, and a Go build
          # under aarch64-linux's emulation overruns the CI job timeout.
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

          secrets-sops =
            if
              secretsSopsOnOk && secretsSopsOffOk && secretsSopsOffWithSecretsDeclaredOk && secretsSopsNoSystemdOk
            then
              pkgs.runCommand "check-secrets-sops" { } "touch $out"
            else
              throw ''
                secrets-sops: modules/secrets-sops.nix isn't translating
                atelier.sops.file/.secrets into sops.* the way it's supposed
                to (on=${builtins.toJSON secretsSopsOnOk}
                off=${builtins.toJSON secretsSopsOffOk}
                offWithSecretsDeclared=${builtins.toJSON secretsSopsOffWithSecretsDeclaredOk}
                noSystemd=${builtins.toJSON secretsSopsNoSystemdOk}).
              '';

          sops-install-secrets =
            if systemsLib.isX86Darwin system then
              sopsInstallSecrets
            else
              pkgs.runCommand "check-sops-install-secrets-eval" { } ''
                # ${builtins.unsafeDiscardStringContext sopsInstallSecrets.drvPath}
                touch $out
              '';

          formatting = treefmtEval.${system}.config.build.check self;
        }
      );
    };
}
