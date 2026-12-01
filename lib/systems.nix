# Everything about "which pkgs, home-manager and nix-darwin does a system
# use": one cohesive unit rather than the same bindings spread across
# flake.nix and lib/mkConfigs.nix, which both import this.
{
  nixpkgs,
  home-manager,
  nix-darwin,
}:
let
  inherit (nixpkgs) lib;

  allSystems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  linuxSystems = [
    "x86_64-linux"
    "aarch64-linux"
  ];
  darwinSystems = lib.subtractLists linuxSystems allSystems;

  isLinux = s: builtins.elem s linuxSystems;

  pkgsConfig = {
    allowUnfree = true;
  };

  pkgsFor =
    system:
    import nixpkgs {
      inherit system;
      config = pkgsConfig;
    };
  # Home Manager's module code is coupled to its nixpkgs release: a mismatched
  # pair evaluates but emits deprecation warnings and can silently generate
  # wrong config (HM itself only warns, via home.enableNixpkgsReleaseCheck).
  # Fail evaluation instead, so drift can't be ignored.
  hmRelease = hm: (builtins.fromJSON (builtins.readFile (hm + "/release.json"))).release;
  checkReleasePair =
    label: hm: npkgs:
    let
      hmVer = hmRelease hm;
      npkgsVer = npkgs.lib.trivial.release;
    in
    lib.throwIf (hmVer != npkgsVer) ''
      ${label}: home-manager (${hmVer}) and nixpkgs (${npkgsVer}) releases disagree.

      Home Manager modules are coupled to their nixpkgs release; a mismatched
      pair produces deprecation warnings and can generate incorrect config.

      Fix: update both inputs of this pair together: `just update`.
    '' true;

  pairOk = checkReleasePair "rolling" home-manager nixpkgs;

  # The one, single definition of this repo's homeConfigurations naming
  # scheme: flake.nix's own matrix construction and docs-gen.nix's
  # profile table both call this directly now, instead of docs-gen.nix
  # carrying a second copy reconciled by an eval-time throw. A renamed
  # scheme can no longer make the two disagree; there is only one function.
  mkHomeConfigName =
    tierName: withGui: arch:
    tierName
    + (lib.optionalString withGui "-gui")
    + (lib.optionalString (arch == "aarch64-linux") "-aarch64");
in
{
  inherit
    allSystems
    linuxSystems
    darwinSystems
    isLinux
    pkgsConfig
    pkgsFor
    pairOk
    mkHomeConfigName
    ;

  hmLib = home-manager.lib;
  hmDarwinModule = home-manager.darwinModules.home-manager;
  darwinLib = nix-darwin;
  nixosHmModule = home-manager.nixosModules.home-manager;
}
