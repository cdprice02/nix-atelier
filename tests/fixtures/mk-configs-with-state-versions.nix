# mkConfigs with the fixture stateVersions added to every Config, for this
# repo's own dogfood and test Configs: the framework sets no stateVersion, so
# each Config declares one.
mkConfigs: args:
let
  features = args.features or { };
in
mkConfigs (
  args
  // {
    features = features // {
      extraModulePaths = (features.extraModulePaths or [ ]) ++ [ (toString ./state-version-home.nix) ];
      extraSystemModulePaths = (features.extraSystemModulePaths or [ ]) ++ [
        (toString ./state-version-system.nix)
      ];
    };
  }
)
