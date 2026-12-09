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
      # A real directory holding a link per file, so the tool that owns the
      # tree can write beside the linked files.
      for dir in .claude .config/nvim .config/git/gitalias; do
        [[ -d "$(_abs home-files/$dir)" && ! -L "$(_abs home-files/$dir)" ]] \
          || fail "$dir should be a real directory, not a link to the store"
      done
      assertLinkExists home-files/.claude/settings.json
      [[ "$(readlink "$(_abs home-files/.claude/settings.json)")" == /nix/store/* ]] \
        || fail "settings.json should link into the Nix store"
      assertFileExists home-files/.claude/settings.json
      assertLinkExists home-files/.config/nvim/init.lua
      assertFileExists home-files/.config/nvim/init.lua
      assertFileExists home-files/.config/git/gitalias/gitalias.txt
    '';
  };

  dotfile-claude-skills-all-resolve = {
    nmt.description = ''
      claude-config's skills/ entries are relative links into a sibling
      skills tree. With the default source none dangles, and each skill
      resolves to a directory holding a SKILL.md.
    '';
    nmt.script = ''
      skills="$(_abs home-files/.claude/skills)"
      [[ -d "$skills" ]] || fail ".claude/skills should exist"
      dangling="$(find "$skills" -xtype l)"
      [[ -z "$dangling" ]] || fail "dangling skill links: $dangling"
      count=0
      for skill in "$skills"/*; do
        [[ -f "$skill/SKILL.md" ]] || fail "$skill has no SKILL.md"
        count=$((count + 1))
      done
      (( count > 0 )) || fail "no skills linked"
    '';
  };
}
