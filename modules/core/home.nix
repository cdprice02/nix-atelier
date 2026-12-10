{
  lib,
  pkgs,
  user,
  ...
}:
{
  home = {
    inherit (user) username;
    # mkForce overrides HM's default homeDirectory derivation, which is unreliable
    # on WSL2 and non-standard Linux setups where /home may not match expectations.
    homeDirectory = lib.mkForce (
      if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${user.username}" else "/home/${user.username}"
    );

    # Each Config names its own stateVersion: it gates Home Manager's
    # migration behavior, so a framework default would silently move every
    # consumer on a bump. The throw turns a missing value into a clear error.
    stateVersion = lib.mkDefault (
      throw "home.stateVersion is not set: set it in this Config's modules, to the release it was first switched on (see `home-manager news`)"
    );
  };
}
