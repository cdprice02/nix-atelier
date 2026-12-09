# The desktop app pairs with the `bw` CLI from modules/features/bitwarden.nix;
# the cask needs macOS 12 or newer.
{
  homebrew.casks = [ "bitwarden" ];
}
