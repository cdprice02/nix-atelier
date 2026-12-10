# Settings for the `work` Config in flake.nix: anything too niche for a
# nix-atelier feature, or that only makes sense for this one Config. A plain Home Manager module: add any option here the way you
# would in home.nix.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  # mkForce is required: nix-atelier sets your identity at a normal
  # priority, so an equal-priority override conflicts instead of winning.
  programs.git.settings.user = {
    name = lib.mkForce "Your Work Name";
    email = lib.mkForce "you@work.example.com";
  };

  home.packages = with pkgs; [
    hello # stand-in for a tool only this Config needs
  ];

  home.sessionVariables = {
    MY_WORK_ONLY_VAR = "some-config-specific-value";
  };

  home.sessionPath = [
    "${config.home.homeDirectory}/bin" # e.g. scripts synced here by another tool
  ];
}
