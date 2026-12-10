# The selectors every feature reads: the tier that sets their enable
# defaults, and whether this Config has a desktop. Each feature declares its
# own `atelier.features.<name>.enable` (see lib/features.nix). `tierNames` is
# a module argument so the feature declarations are loaded once, by lib/.
{ lib, tierNames, ... }:
{
  options.atelier = {
    tier = lib.mkOption {
      type = lib.types.enum tierNames;
      default = "full";
      description = "Which features are on by default: `minimal` none, `full` every feature that is not opt-in. Each feature's own `atelier.features.<name>.enable` overrides it.";
    };
    gui.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether this Config has a desktop. Features that ship a GUI half install it only when this is set.";
    };
  };
}
