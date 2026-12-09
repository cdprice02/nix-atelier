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
    # Installs the pre-commit hook from `nix develop` and exposes the same hook
    # set as a flake check, so the hook and CI cannot disagree.
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # home-manager's own module test framework (see tests/nmt/harness.nix).
    # Test-only, no runtime footprint in any real config, but a real flake
    # input rather than a hand-pinned fetchTarball so it rides `just update`
    # and Dependabot's lock-file visibility the same as everything else this
    # framework depends on. Has no flake.nix of its own (confirmed directly),
    # so flake = false; pinned to a release tag.
    nmt = {
      url = "git+https://git.sr.ht/~rycee/nmt?ref=refs/tags/v0.5.1";
      flake = false;
    };
    # The default source of each atelier.dotfiles entry: pinned here, linked
    # read-only from the store. A fork swaps one with `follows`; a Config
    # edits its own copy live by pointing `source` at a local clone.
    claude-config = {
      url = "github:cdprice02/claude-config";
      flake = false;
    };
    nvim-config = {
      url = "github:cdprice02/nvim-config";
      flake = false;
    };
    gitalias = {
      url = "github:GitAlias/gitalias";
      flake = false;
    };
    # The skills claude-config's skills/ links point into: see
    # modules/features/claude.nix for where it is placed.
    skills = {
      url = "github:cdprice02/skills/43803b2b41657b3540160cb72004ae435e25711f";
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
      git-hooks,
      nmt,
      claude-config,
      nvim-config,
      gitalias,
      skills,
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
      # set via lib.mkConfigs's identity/extraConfig arguments; never here,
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

      # One hook set, two consumers: the devShell installs it as a git hook and
      # `checks.pre-commit` runs it in CI. gitleaks scans the staged diff, which
      # a sandboxed check has no git repo to read, so only the hook enables it;
      # security.yml scans the full history with the devShell's gitleaks.
      preCommitFor =
        system: withGitleaks:
        git-hooks.lib.${system}.run {
          src = ./.;
          hooks = {
            treefmt = {
              enable = true;
              package = treefmtEval.${system}.config.build.wrapper;
            };
            trim-trailing-whitespace.enable = true;
            end-of-file-fixer.enable = true;
            check-merge-conflicts.enable = true;
            check-added-large-files.enable = true;
            gitleaks.enable = withGitleaks;
          };
        };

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
      # compositor and the tier registry; neither is defined here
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
        dotfileInputs = {
          claude = claude-config;
          nvim = nvim-config;
          inherit gitalias skills;
        };
      };
      inherit (mkConfigsLib) mkProfile tiers;

      # ── Test harness (nmt) ───────────────────────────────────────────────────
      # See tests/nmt/harness.nix for the harness itself: scrubbed,
      # build-free module composition plus the nmt test-runner wiring. Only
      # testUser and mkNmtTests cross back into this file; the rest
      # (nmtSrc, scrubDerivation, mustStayReal, mkScrubbedPkgs,
      # hmInputFor/hmModulesFor/hmLibFor, mkNmtModules itself) stays internal
      # to the harness; mkNmtModules is only ever called from mkNmtTests.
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
      # environment, and it's always the `full` tier; a headless or minimal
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
      # bare path, matching extraModulePaths' own string convention; this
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
      # have one; full-nixos/full-nixos-aarch64 build against a synthetic
      # hardware fixture and were never meant to run `nixos-rebuild switch`
      # anywhere real.
      inherit (thisRepoConfigs) nixosConfigurations;

      # ── devShells ────────────────────────────────────────────────────────────
      # `nix develop`: the treefmt wrapper and gitleaks, with the pre-commit
      # hook installed from the same hook set `checks.pre-commit` runs in CI.
      # The tools come from this flake's nixpkgs, so there is no separately
      # pinned version to drift.
      devShells = nixpkgs.lib.genAttrs allSystems (
        system:
        let
          pkgs = pkgsFor system;
          hooks = preCommitFor system true;
        in
        {
          default = pkgs.mkShell {
            inherit (hooks) shellHook;
            packages = [ treefmtEval.${system}.config.build.wrapper ] ++ hooks.enabledPackages;
          };
        }
      );

      # ── formatter ────────────────────────────────────────────────────────────
      # `nix fmt`: the treefmt wrapper, the same one the pre-commit hook and
      # the `pre-commit` check below run, so editor, hook and CI agree.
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
      # Eval-level and nmt checks live one file per area under tests/, listed
      # in tests/default.nix. Nothing here builds a real profile closure, so
      # every system in `allSystems` gets the same set; `build-linux` and
      # `build-darwin` are the only things that do.
      checks = nixpkgs.lib.genAttrs allSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        import ./tests {
          inherit
            self
            system
            pkgs
            mkConfigsLib
            mkProfile
            mkNmtTests
            features
            tiers
            testUser
            nixosHardwareStub
            ;
          nixIndexModule = nix-index-database.homeModules.nix-index;
        }
        // {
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

          pre-commit = preCommitFor system false;
        }
      );
    };
}
