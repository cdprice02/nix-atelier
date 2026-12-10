{
  lib,
  pkgs,
  user,
  ...
}:
{
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  users.users.${user.username} = {
    isNormalUser = true;
    description = user.username;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;

  system.stateVersion = lib.mkDefault (
    throw "system.stateVersion is not set: set it in this Config's systemModules, to the release it was first installed on"
  );
}
