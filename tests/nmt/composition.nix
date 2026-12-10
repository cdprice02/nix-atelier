# Composition variant: runs against an nmt instance whose Config disables the
# tmux feature and adds fixtures/private-identity.nix as one of its modules
# (the nmt-composition-* checks), proving both escape hatches actually work
# rather than just evaluating without error. Combined into one instance
# instead of two separate ones: a real machine plausibly uses both at once (a
# private module plus a disabled feature), and there's no interaction between them
# worth isolating.
{
  disabled-feature-drops-tmux = {
    nmt.description = ''
      Disabling the tmux feature should remove tmux.conf entirely, not just
      leave it unconfigured.
    '';
    nmt.script = ''
      assertPathNotExists home-files/.config/tmux/tmux.conf
    '';
  };

  extra-module-overrides-git-identity = {
    nmt.description = ''
      A Config's own module layers a private module on top of the Config's modules;
      fixtures/private-identity.nix mirrors templates/default/machines/work.nix's
      identity-override shape (lib.mkForce on the identity) to
      prove the mechanism a real private module actually relies on: core/git.nix
      sets the personal identity at a real priority (not mkDefault), so an
      override without force would conflict rather than win.
    '';
    nmt.script = ''
      assertFileContains home-files/.config/git/config 'name = "Fixture Override"'
      assertFileContains home-files/.config/git/config 'email = "fixture-override@example.com"'
    '';
  };
}
