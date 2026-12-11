# Minimal-tier coverage: every other nmt instance uses the full tier, so this
# confirms both halves of tier selection. The core modules, env.nix,
# native-installers.nix and caret are imported unconditionally and survive;
# tier-gated feature modules (tmux.nix, lang-node.nix, ...) are absent, not
# merely empty.
{
  minimal-tier-keeps-always-on-modules = {
    nmt.description = ''
      core (ssh config, git identity) and its secrets/env sourcing
      (also core, not feature-gated) still render under minimal: these
      come from the always-on module list, never from a tier's
      feature set.
    '';
    nmt.script = ''
      assertFileContains home-files/.ssh/config 'IdentityFile ~/.ssh/test'
      assertFileContains home-files/.config/git/config '[user]'
      assertFileContains home-files/.zshrc 'secrets/env'
    '';
  };

  minimal-tier-drops-every-feature-module = {
    nmt.description = ''
      tmux.nix (features/tmux.nix) and lang-node.nix's fnm integration are
      both `full`-tier feature modules (tiers.full = every feature
      declaration that is not opt-in); minimal's empty feature list means neither is
      imported at all, not merely configured to render nothing.
    '';
    nmt.script = ''
      assertPathNotExists home-files/.config/tmux/tmux.conf
      assertFileNotRegex home-files/.zshrc 'fnm env --use-on-cd'
    '';
  };
}
