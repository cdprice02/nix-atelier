# The daemon needs root, so the real work is the system half: the
# `tailscale-app` cask on darwin (the standalone app, not nix-darwin's bare
# CLI daemon with no menu-bar client) and services.tailscale on NixOS. A
# standalone Home Manager config has nothing to run it with, so it installs
# nothing.
{ mkFeature, ... }:
mkFeature {
  description = "the Tailscale client";
  darwin.atelier.gui.casks = [ "tailscale-app" ];
  nixos.services.tailscale.enable = true;
}
