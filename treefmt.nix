# Config for treefmt-nix (see parts/formatter.nix and
# lib/framework.nix for the wiring). One config, shared by
# `nix fmt`, .pre-commit-config.yaml, and CI.
_: {
  # Root detection by .git/config fails in a git worktree, where .git is a
  # file; flake.nix exists in every checkout.
  projectRootFile = "flake.nix";
  programs.nixfmt.enable = true;
  programs.statix.enable = true;
  programs.deadnix.enable = true;
  programs.nixf-diagnose.enable = true;
  programs.actionlint.enable = true;
  programs.yamllint = {
    enable = true;
    # The stock ruleset makes 80-column lines and the `on:` key of a workflow
    # hard errors; "relaxed" keeps correctness rules (duplicate keys,
    # trailing whitespace) as errors and demotes style rules to warnings.
    settings.extends = "relaxed";
  };
  programs.mdformat = {
    enable = true;
    # Without these plugins mdformat drops YAML frontmatter and does not
    # preserve GFM tables. `plugins` is the option treefmt-nix builds its
    # final package from; a hand-wrapped `package` is discarded.
    plugins = ps: [
      ps.mdformat-frontmatter
      ps.mdformat-gfm
    ];
    # Keeps ordered lists numbered 1, 2, 3 instead of flattening to "1.".
    settings.number = true;
    # The generated references are checked byte-for-byte by docs-drift
    # (parts/docs.nix), and mdformat-gfm pads table columns the generators
    # render tight, so formatting them would fail that check.
    excludes = [
      "docs/configs.md"
      "docs/options.md"
      "docs/tools.md"
    ];
  };
}
