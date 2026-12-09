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

    # stateVersion gates Home Manager's migration behavior (default file
    # locations/formats), not a version pin: bumping it can require manual
    # data migration on a machine that has already applied an older value.
    # Before switching on an existing machine, diff `home-manager news`
    # output and check for anything relevant to programs enabled here (git,
    # zsh, tmux, vim, ssh).
    stateVersion = "25.05";
  };
}
