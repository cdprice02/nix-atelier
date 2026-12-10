# The selectors every feature reads: the tier that sets their enable
# defaults, and whether this Config has a desktop. Each feature declares its
# own `atelier.features.<name>.enable` (see lib/features.nix).
{ lib, ... }:
let
  inherit (import ../lib/features.nix { inherit lib; }) tiers;
in
{
  options.atelier = {
    tier = lib.mkOption {
      type = lib.types.enum (builtins.attrNames tiers);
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
