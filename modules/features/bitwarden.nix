# The CLI on every OS. The desktop app is a separate half: Linux GUI
# configs get bitwarden-gui-linux.nix, darwin gets the cask from the system
# half (see modules/features.nix). The CLI has no agent:
# `export BW_SESSION="$(bw unlock --raw)"` per shell.
{ pkgs, ... }:
{
  home.packages = [
    (
      if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs.callPackage ../../pkgs/bitwarden-cli-darwin.nix { }
      else
        pkgs.bitwarden-cli
    )
  ];
}
