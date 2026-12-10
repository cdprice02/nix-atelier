# Eval-level and nmt checks, one file per area under tests/ (listed in
# tests/default.nix). The system-specific ones are `checks`; the rest, plus the
# formatting and hook check, are the `lint` package, built once per CI run.
# Nothing here builds a real Config closure; the build-* workflow jobs are the
# only ones that do.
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
    declarations
    tiers
    userBase
    installedPackageNames
    nixosHardwareStub
    preCommitFor
    ;
  inherit (mkConfigsLib) mkFeature;

  # Fixtures are declared through flakeModules.default, the way a consumer
  # declares Configs; see tests/fixtures.nix.
  fixtures = import ../tests/fixtures.nix {
    inherit (inputs.nixpkgs) lib;
    inherit inputs self;
    identity = userBase;
  };

  # The nmt harness scrubs a fixture Config's packages so no real package
  # builds; only mkNmtTests crosses back into the checks.
  nmtHarness = import ../tests/nmt/harness.nix {
    inherit (inputs) nixpkgs nmt;
    inherit pkgsFor installedPackageNames userBase;
    inherit (fixtures) mkFixture;
  };
  inherit (nmtHarness) mkNmtTests;
in
{
  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
      tests = import ../tests {
        inherit
          self
          inputs
          system
          pkgs
          mkNmtTests
          mkFeature
          declarations
          tiers
          nixosHardwareStub
          ;
      };
    in
    {
      checks = tests.perSystem;

      # Everything whose result is the same on every system, built once by the
      # lint job (`nix build .#lint`) instead of by each system's flake check.
      packages.lint = pkgs.linkFarm "lint" (tests.lint // { pre-commit = preCommitFor system false; });
    };
}
