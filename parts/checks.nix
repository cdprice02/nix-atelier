# Eval-level and nmt checks, one file per area under tests/ (listed in
# tests/default.nix), plus the formatting and hook check. Nothing here builds
# a real Config closure, so every system gets the same set; the build-*
# workflow jobs are the only ones that do.
{
  self,
  inputs,
  framework,
  ...
}:
let
  inherit (framework)
    pkgsFor
    mkConfigsLib
    mkProfile
    declarations
    tiers
    userBase
    installedPackageNames
    nixosHardwareStub
    preCommitFor
    ;

  # The nmt harness composes scrubbed, build-free module lists; only testUser
  # and mkNmtTests cross back into the checks.
  nmtHarness = import ../tests/nmt/harness.nix {
    inherit (inputs)
      nixpkgs
      home-manager
      nmt
      ;
    inherit
      pkgsFor
      mkProfile
      installedPackageNames
      userBase
      ;
    inherit (mkConfigsLib) mkUser;
  };
  inherit (nmtHarness) testUser mkNmtTests;

  # One home, one darwin and one NixOS Config declared through the flake-parts
  # module, evaluated once and shared by every system's checks: the
  # equivalence check compares them with the same Configs from mkConfigs.
  flakeModuleFixtures = {
    identity = userBase;
    outputs = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ self.flakeModules.default ];
      systems = framework.allSystems;
      atelier = {
        sharedModules = [ (import ../tests/fixtures/state-version-home.nix) ];
        sharedSystemModules = [ ../tests/fixtures/state-version-system.nix ];
        identity = {
          inherit (userBase)
            username
            name
            email
            github
            ;
        };
        configs = {
          home.equivalent.system = "x86_64-linux";
          darwin.equivalent.system = "aarch64-darwin";
          nixos.equivalent = {
            system = "x86_64-linux";
            hardwareModule = nixosHardwareStub;
            gui.enable = true;
          };
        };
      };
    };
  };
in
{
  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
    in
    {
      checks =
        import ../tests {
          inherit
            self
            system
            pkgs
            mkProfile
            mkNmtTests
            declarations
            tiers
            testUser
            nixosHardwareStub
            ;
          inherit inputs flakeModuleFixtures;
          mkConfigsLib = mkConfigsLib // {
            mkConfigs = import ../tests/fixtures/mk-configs-with-state-versions.nix mkConfigsLib.mkConfigs;
          };
          nixIndexModule = inputs.nix-index-database.homeModules.nix-index;
        }
        // {
          pre-commit = preCommitFor system false;
        };
    };
}
