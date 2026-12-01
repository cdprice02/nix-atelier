# Deliberately empty. Tailscale needs `tailscaled` running as root under a
# system service, which Home Manager cannot provide, and a CLI with no daemon
# to talk to is worse than nothing. The real install is the system half
# registered in modules/features.nix: system/features/tailscale-darwin.nix
# and tailscale-nixos.nix.
{ }
