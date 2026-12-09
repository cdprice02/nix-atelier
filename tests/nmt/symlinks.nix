# Dotfile links: claude.nix, neovim.nix and git.nix each declare one
# atelier.dotfiles entry with its pinned input as the source, none gated on
# anything, so all are in the default full/headless fixture and this runs
# against the harness's baseline instance.
{
  dotfiles-link-pinned-inputs-by-default = {
    nmt.description = ''
      With no override each entry links its pinned flake input straight from
      the Nix store (no out-of-store hop): a fresh Config needs no clone and
      no SSH key. Each target is read through the link, which proves it
      resolves to the input's real content rather than a dangling path.
    '';
    nmt.script = ''
      assertLinkExists home-files/.claude
      [[ "$(readlink "$(_abs home-files/.claude)")" == /nix/store/* ]] \
        || fail ".claude should link into the Nix store, got: $(readlink "$(_abs home-files/.claude)")"
      assertFileExists home-files/.claude/settings.json

      assertLinkExists home-files/.config/nvim
      [[ "$(readlink "$(_abs home-files/.config/nvim)")" == /nix/store/* ]] \
        || fail ".config/nvim should link into the Nix store"
      assertFileExists home-files/.config/nvim/init.lua

      assertLinkExists home-files/.config/git/gitalias
      assertFileExists home-files/.config/git/gitalias/gitalias.txt
    '';
  };
}
