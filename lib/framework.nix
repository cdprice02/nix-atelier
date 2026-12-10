# The bindings the flake's parts and the exported flake-parts module share,
# built once from the flake inputs: the resolved systems, the mkConfigs
# library with every input module threaded in, the placeholder identity and
# the formatter and hook sets. `self` is read only lazily, by
# installedPackageNames, so evaluating the module for a consumer never forces
# this repo's own dogfood configs.
{ inputs, self }:
let
  inherit (inputs)
    nixpkgs
    home-manager
    nix-darwin
    caret
    nix-index-database
    sops-nix
    mac-app-util
    nix-homebrew
    treefmt-nix
    git-hooks
    claude-config
    nvim-config
    gitalias
    skills
    ;

  systemsLib = import ./systems.nix {
    inherit nixpkgs home-manager nix-darwin;
  };
  inherit (systemsLib) allSystems;

  mkConfigsLib = import ./mkConfigs.nix {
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

  # A placeholder, deliberately: this repo is consumed, not forked and edited
  # (templates/default/flake.nix is the real example). The configs built from
  # it prove the entry points work standalone and are never switched to on a
  # real machine. A real identity, and any per-machine values, belong in a
  # consumer's own flake, since this repo is public and this value is
  # committed.
  userBase = {
    username = "yourusername";
    name = "Your Name";
    email = "you@example.com";
    github.user = "yourgithubname";
  };

  treefmtEval = nixpkgs.lib.genAttrs allSystems (
    system: treefmt-nix.lib.evalModule nixpkgs.legacyPackages.${system} ../treefmt.nix
  );

  # One hook set, two consumers: the devShell installs it as a git hook and
  # `checks.pre-commit` runs it in CI. gitleaks scans the staged diff, which a
  # sandboxed check has no git repo to read, so only the hook enables it;
  # security.yml scans the full history with the devShell's gitleaks.
  preCommitFor =
    system: withGitleaks:
    git-hooks.lib.${system}.run {
      src = ../.;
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

  # Realized packages across every dogfood Config: reuses the real
  # composition rather than re-scanning modules/features, so it also catches
  # packages home-manager's own program modules inject implicitly. The tool
  # reference reads the packages; the nmt harness's package scrubbing reads
  # their identities.
  installedPackages =
    let
      user = mkConfigsLib.mkUser userBase;
      homePkgLists = map (cfg: cfg.config.home.packages) (builtins.attrValues self.homeConfigurations);
      nestedPkgLists = map (cfg: cfg.config.home-manager.users.${user.username}.home.packages) (
        builtins.attrValues self.darwinConfigurations ++ builtins.attrValues self.nixosConfigurations
      );
    in
    nixpkgs.lib.flatten (homePkgLists ++ nestedPkgLists);
  installedPackageNames = nixpkgs.lib.unique (map (p: p.pname or p.name) installedPackages);
in
{
  inherit
    systemsLib
    mkConfigsLib
    userBase
    treefmtEval
    preCommitFor
    installedPackages
    installedPackageNames
    ;
  inherit (systemsLib) allSystems pkgsFor;
  inherit (mkConfigsLib) mkProfile tiers declarations;
  user = mkConfigsLib.mkUser userBase;

  # Build-verified only: there is no NixOS hardware in the loop, so the
  # synthetic fixture has just enough (a root filesystem, a grub device) for
  # system.build.toplevel to evaluate. A string, matching the string-path
  # convention of mkConfigs's hardwareModule.
  nixosHardwareStub = toString ../tests/fixtures/nixos-hardware-stub.nix;
}
