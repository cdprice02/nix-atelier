{
  description = "nix system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # The module system for the flake's own outputs and for consumers: the
    # exported flakeModules.default is a flake-parts module.
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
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
    # Imported with every config, inert unless atelier.features.secrets.file is set: see
    # modules/features/secrets.nix.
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
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      _:
      let
        framework = import ./lib/framework.nix { inherit inputs self; };
      in
      {
        systems = framework.allSystems;
        _module.args = { inherit framework; };
        imports = [
          ./parts/configs.nix
          ./parts/checks.nix
          ./parts/docs.nix
          ./parts/demo.nix
          ./parts/formatter.nix
        ];
      }
    );
}
