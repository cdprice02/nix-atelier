# Feature selection: platform filtering, opt-in features, and tailscale's
# system-level half. Pure eval: no closure is built.
{
  system,
  lib,
  mkEvalCheck,
  mkConfigsLib,
  mkProfile,
  features,
  tiers,
  testUser,
  testIdentity,
  nixIndexModule,
  nixosHardwareStub,
  ...
}:
let
  inertModule = ./nmt/fixtures/inert-feature.nix;

  # A synthetic entry layered on the registry rather than a real one: no
  # real feature has an `unsupported` list, and adding a throwaway one to
  # features.nix would pollute `full` for every user.
  fixtureFeatures = features // {
    fixture-unsupported = {
      module = inertModule;
      unsupported = [ system ];
    };
  };
  otherSystem = if system == "aarch64-linux" then "x86_64-linux" else "aarch64-linux";
  filteringModsFor =
    testSystem:
    mkProfile {
      tier = "minimal";
      withGui = false;
      system = testSystem;
      userData = testUser // {
        extraFeatures = [ "fixture-unsupported" ];
      };
      featuresOverride = fixtureFeatures;
    };

  # Evaluated on x86_64-linux whatever `system` is.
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
  withIndex =
    (mkConfigsLib.mkConfigs {
      identity = testIdentity;
      configs.home.with-index = {
        system = "x86_64-linux";
        tier = "minimal";
        features.extra = [ "nix-index" ];
      };
    }).homeConfigurations.with-index.config.home.packages;

  tailscaleConfigs = mkConfigsLib.mkConfigs {
    identity = testIdentity;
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
  tailscaleCasks =
    name: map (c: c.name) tailscaleConfigs.darwinConfigurations.${name}.config.homebrew.casks;
in
{
  feature-platform-filtering = mkEvalCheck "feature-platform-filtering" {
    dropped-on-unsupported-system = !(builtins.elem inertModule (filteringModsFor system));
    kept-on-other-system = builtins.elem inertModule (filteringModsFor otherSystem);
  };

  # nix-index's input module enables programs.nix-index on import, so it
  # must never ride along unselected.
  feature-opt-in = mkEvalCheck "feature-opt-in" {
    absent-from-full-tier = !(builtins.elem "nix-index" tiers.full);
    input-module-absent-from-full = !(builtins.elem nixIndexModule (optInModsFor "full" [ ]));
    selected-by-extra = builtins.elem nixIndexModule (optInModsFor "minimal" [ "nix-index" ]);
    comma-installed = builtins.any (p: lib.hasPrefix "comma-with-db-" (p.name or "")) withIndex;
  };

  # darwin gets the cask and NixOS the service, both dropped by
  # features.exclude; standalone Home Manager installs nothing; the minimal
  # tier selects no system modules at all.
  feature-tailscale = mkEvalCheck "feature-tailscale" {
    darwin-on = builtins.elem "tailscale-app" (tailscaleCasks "on");
    darwin-excluded = !(builtins.elem "tailscale-app" (tailscaleCasks "off"));
    nixos-on = tailscaleConfigs.nixosConfigurations.on.config.services.tailscale.enable;
    nixos-excluded = !tailscaleConfigs.nixosConfigurations.off.config.services.tailscale.enable;
    home-noop =
      !(builtins.any (
        p: lib.hasPrefix "tailscale" (p.pname or p.name or "")
      ) tailscaleConfigs.homeConfigurations.on.config.home.packages);
    minimal-absent-darwin =
      mkConfigsLib.mkSystemModules {
        kind = "darwin";
        tier = "minimal";
        system = "x86_64-linux";
        userData = testUser;
      } == [ ];
    minimal-absent-nixos =
      mkConfigsLib.mkSystemModules {
        kind = "nixos";
        tier = "minimal";
        system = "x86_64-linux";
        userData = testUser;
      } == [ ];
  };
}
