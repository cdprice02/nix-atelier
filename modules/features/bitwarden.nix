# The CLI on every OS. The desktop app comes with a GUI: the Linux package
# here, the darwin cask from the system half. The CLI has no agent:
# `export BW_SESSION="$(bw unlock --raw)"` per shell.
{ mkFeature, ... }:
mkFeature {
  description = "the Bitwarden CLI and, with a GUI, the desktop app";
  home =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      home.packages = [
        (
          if pkgs.stdenv.hostPlatform.isDarwin then
            pkgs.callPackage ../../pkgs/bitwarden-cli-darwin.nix { }
          else
            pkgs.bitwarden-cli
        )
      ]
      ++ lib.optional (
        pkgs.stdenv.hostPlatform.isLinux && config.atelier.gui.enable
      ) pkgs.bitwarden-desktop;
    };
  # The cask pairs with the `bw` CLI above; it needs macOS 12 or newer.
  darwin.atelier.gui.casks = [ "bitwarden" ];
}
