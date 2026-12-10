# Builds test fixtures the way a consumer does: a flake-parts evaluation that
# imports flakeModules.default and declares Configs under `atelier`. Every
# eval check and nmt instance takes its Configs from here, so a test exercises
# the exported interface and nothing beside it.
{
  lib,
  inputs,
  self,
  identity,
}:
{
  # `atelier` is the module's option set; the identity defaults to the shared
  # test one. The result is the flake's homeConfigurations, darwinConfigurations
  # and nixosConfigurations.
  mkFixture =
    atelier:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        self.flakeModules.default
        # The framework sets no stateVersion; list options concatenate, so a
        # fixture's own shared modules add to these.
        {
          atelier.sharedModules = [ ./fixtures/state-version-home.nix ];
          atelier.sharedSystemModules = [ ./fixtures/state-version-system.nix ];
        }
      ];
      systems = [ "x86_64-linux" ];
      atelier = {
        inherit identity;
      }
      // atelier;
    };

  # Home Manager modules, for a Config's `modules`. The feature setters take a
  # default priority, so a Config's own setting wins.
  tier = name: { atelier.tier = name; };
  featuresOn = names: {
    atelier.features = lib.genAttrs names (_: {
      enable = lib.mkDefault true;
    });
  };
  featuresOff = names: {
    atelier.features = lib.genAttrs names (_: {
      enable = lib.mkDefault false;
    });
  };
}
