# A dotfile whose source is a local path links that path instead of the
# store, and a Config can add an entry of its own. Runs in an nmt instance
# layering fixtures/dotfiles-local.nix over the default fixture.
{
  dotfile-with-local-source-links-that-path = {
    nmt.description = ''
      Setting `source` to a path outside the store links that path (through
      an out-of-store symlink, so edits there need no switch); the entries it
      does not touch keep their pinned input.
    '';
    nmt.script = ''
      # home-files/<target> is a store symlink whose own target is the clone.
      assertLinkExists home-files/.config/nvim
      hop1="$(readlink "$(_abs home-files/.config/nvim)")"
      [[ "$(readlink "$hop1")" == /home/live/nvim-config ]] \
        || fail ".config/nvim should resolve to /home/live/nvim-config, got: $(readlink "$hop1") (via $hop1)"

      assertFileExists home-files/.claude/marker
    '';
  };

  dotfile-of-its-own-lands-at-its-target = {
    nmt.description = ''
      A Config's own entry links its source's files at its target under the
      home directory.
    '';
    nmt.script = ''
      assertLinkExists home-files/.config/extra/marker
      assertFileContains home-files/.config/extra/marker 'extra dotfile'
    '';
  };

  claude-config-source-swap-keeps-skills = {
    nmt.description = ''
      Setting atelier.features.claude.configSource replaces the claude-config files
      and keeps the composed skills: the fixture's own file lands at
      ~/.claude and its relative skill link resolves.
    '';
    nmt.script = ''
      assertFileContains home-files/.claude/marker fixture
      assertFileExists home-files/.claude/skills/tdd/SKILL.md
      [[ -z "$(find "$(_abs home-files/.claude/skills)" -xtype l)" ]] \
        || fail "dangling skill link under .claude/skills"
    '';
  };
}
