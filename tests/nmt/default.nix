# nmt's assertion-level checks over rendered output, one harness instance per
# variant, and the only place instances are registered. nmt's own `build`
# attrset carries an `all` aggregate that depends on every test in the
# instance, surfacing here as `<prefix>-all`. Each derivation is renamed to
# its attribute name, which nmt would otherwise prefix with `nmt-test-`.
{
  system,
  lib,
  mkNmtTests,
  ...
}:
let
  instance =
    prefix: args:
    lib.mapAttrs' (name: drv: {
      name = "${prefix}-${name}";
      value = drv.overrideAttrs { name = "${prefix}-${name}"; };
    }) (mkNmtTests ({ inherit system; } // args)).build;
in
instance "nmt" { tests = import ./base.nix { inherit system; }; }
# gui = true: see gui.nix and its negative counterpart gui-absent.nix,
# which runs in the default instance above.
// instance "nmt-gui" {
  gui = true;
  tests = import ./gui.nix { inherit system lib; };
}
// instance "nmt-composition" {
  modules = [
    { atelier.features.tmux.enable = false; }
    ./fixtures/private-identity.nix
  ];
  tests = import ./composition.nix;
}
# The same mechanism a Config's own module uses, giving
# atelier.nativeInstallers (inert under every other instance's fixture)
# something to render and assert on.
// instance "nmt-declared" {
  modules = [ ./fixtures/declared-options.nix ];
  tests =
    import ./declared/native-installers.nix
    // import ./declared/lang-rust.nix
    // import ./declared/tmux.nix;
}
# A dotfile pointed at a local clone, and one a Config declares itself.
// instance "nmt-claude-flat" {
  modules = [ ./fixtures/claude-flat.nix ];
  tests = {
    inherit (import ./claude-skills.nix) claude-skills-flat-config-gets-every-bucket-skill;
  };
}
// instance "nmt-claude-own-skill" {
  modules = [ ./fixtures/claude-own-skill.nix ];
  tests = {
    inherit (import ./claude-skills.nix) claude-skills-config-entry-wins-over-the-input;
  };
}
// instance "nmt-dotfiles" {
  modules = [ ./fixtures/dotfiles-local.nix ];
  tests = import ./dotfiles-local.nix;
}
# Every other instance defaults to tier = "full"; this is the only one that
# evaluates tiers.minimal's empty feature list through the harness.
// instance "nmt-minimal" {
  tier = "minimal";
  tests = import ./minimal.nix;
}
