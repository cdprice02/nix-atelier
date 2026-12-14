# How the skills input reaches ~/.claude/skills under each claude-config
# layout. Each runs in its own nmt instance (see default.nix) with
# fixtures/claude-flat.nix or fixtures/claude-own-skill.nix layered over the
# default fixture.
{
  claude-skills-flat-config-gets-every-bucket-skill = {
    nmt.description = ''
      A claude-config with no skills/ entries still gets each skill of the
      engineering, productivity and atelier buckets, flat by name, each
      resolving into the store.
    '';
    nmt.script = ''
      assertFileContains home-files/.claude/marker flat
      skills="$(_abs home-files/.claude/skills)"
      [[ -z "$(find "$skills" -xtype l)" ]] || fail "dangling skill link under .claude/skills"
      assertFileExists home-files/.claude/skills/tdd/SKILL.md
      [[ "$(readlink -f "$skills/tdd")" == /nix/store/*/skills/engineering/tdd ]] \
        || fail "tdd should resolve into the skills input, got: $(readlink -f "$skills/tdd")"
      count=0
      for skill in "$skills"/*; do
        [[ -f "$skill/SKILL.md" ]] || fail "$skill has no SKILL.md"
        count=$((count + 1))
      done
      (( count > 1 )) || fail "expected several skills, got $count"
    '';
  };

  claude-skills-config-entry-wins-over-the-input = {
    nmt.description = ''
      A skills/<name> the claude-config provides itself is kept as is; the
      skills input supplies only the names the config lacks.
    '';
    nmt.script = ''
      assertFileContains home-files/.claude/skills/tdd/SKILL.md "the config's own copy"
      assertFileExists home-files/.claude/skills/diagnosing-bugs/SKILL.md
      [[ -z "$(find "$(_abs home-files/.claude/skills)" -xtype l)" ]] \
        || fail "dangling skill link under .claude/skills"
    '';
  };
}
