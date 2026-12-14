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
  inherit (inputs.nixpkgs) lib;
  testIdentity = import ../tests/identity.nix;
  inherit (framework)
    pkgsFor
    builders
    declarations
    tiers
    installedPackageNames
    nixosHardwareStub
    preCommitFor
    formatterFor
    ;
  inherit (builders) mkFeature;

  # Fixtures are declared through flakeModules.default, the way a consumer
  # declares Configs; see tests/fixtures.nix.
  fixtures = import ../tests/fixtures.nix {
    inherit (inputs.nixpkgs) lib;
    inherit inputs self;
    identity = testIdentity;
  };

  # The nmt harness scrubs a fixture Config's packages so no real package
  # builds; only mkNmtTests crosses back into the checks.
  nmtHarness = import ../tests/nmt/harness.nix {
    inherit (inputs) nixpkgs nmt;
    inherit pkgsFor installedPackageNames testIdentity;
    inherit (fixtures) mkFixture;
  };
  inherit (nmtHarness) mkNmtTests;
in
{
  perSystem =
    { system, config, ... }:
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
          preCommitFor
          ;
        formatter = formatterFor system;
      };
    in
    {
      checks = tests.perSystem;

      # Everything whose result is the same on every system, built once by the
      # lint job (`nix build .#lint`) instead of by each system's flake check.
      # It sits in `legacyPackages` because flake check evaluates every
      # `packages` entry on every system, which would repeat all of it per job.
      legacyPackages.nixos-boot-full-nixos = lib.mkIf (system == "x86_64-linux") (
        import ../tests/nixos-boot.nix {
          inherit pkgs;
          nixosConfig = self.nixosConfigurations.full-nixos;
        }
      );

      legacyPackages.lint = pkgs.linkFarm "lint" (
        tests.lint
        // {
          pre-commit = preCommitFor system false;
          inherit (config.legacyPackages) docs-drift;
        }
      );
    };
}
