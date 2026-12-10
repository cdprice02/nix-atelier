# The system stateVersion for dogfood and test darwin and NixOS Configs.
{ pkgs, ... }:
{
  system.stateVersion = if pkgs.stdenv.hostPlatform.isDarwin then 6 else "25.05";
}
