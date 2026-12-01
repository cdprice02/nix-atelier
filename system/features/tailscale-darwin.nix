# The standalone app, not nix-darwin's services.tailscale, which is a bare
# CLI daemon with no menu-bar client.
{
  homebrew.casks = [ "tailscale-app" ];
}
