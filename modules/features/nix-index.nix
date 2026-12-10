# Opt-in: a weekly-moving input and a 64 to 103 MB index download per update.
#
# The nix-index-database module comes from a flake input (see
# featureInputModules in lib/framework.nix). Importing it turns on programs.nix-index
# and links the index into the cache, so `always` pins that to this feature's
# enable and the module stays inert while the feature is off.
{ mkFeature, ... }:
mkFeature {
  description = "the prebuilt nix-index database and comma";
  optIn = true;
  always =
    { lib, cfg, ... }:
    {
      programs.nix-index.enable = lib.mkOverride 900 cfg.enable;
    };
  home = _: {
    programs.nix-index-database.comma.enable = true;
  };
}
