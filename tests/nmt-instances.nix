# nmt's assertion-level checks over rendered output, one harness instance per
# variant. nmt's own `build` attrset carries an `all` aggregate that depends
# on every test in the instance, surfacing here as `<prefix>-all`.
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
      value = drv;
    }) (mkNmtTests ({ inherit system; } // args)).build;
in
instance "nmt" { tests = import ./nmt { inherit system; }; }
# withGui = true: see gui.nix and its negative counterpart gui-absent.nix,
# which runs in the default instance above.
// instance "nmt-gui" {
  withGui = true;
  tests = import ./nmt/gui.nix { inherit system lib; };
}
# excludeFeatures and extraModulePaths together, proving both take effect
# rather than merely evaluating. toString resolves the fixture the way a real
# extraModulePaths string entry resolves.
// instance "nmt-composition" {
  userDataOverrides = {
    excludeFeatures = [ "tmux" ];
    extraModulePaths = [ (toString ./nmt/fixtures/private-identity.nix) ];
  };
  tests = import ./nmt/composition.nix;
}
# The same extraModulePaths mechanism a private machine module uses, giving
# atelier.nativeInstallers (inert under every other instance's fixture)
# something to render and assert on.
// instance "nmt-machine" {
  userDataOverrides.extraModulePaths = [ (toString ./nmt/fixtures/machine-integration.nix) ];
  tests = import ./nmt/machine-integration.nix;
}
# A dotfile pointed at a local clone, and one a Config declares itself.
// instance "nmt-dotfiles" {
  userDataOverrides.extraModulePaths = [ (toString ./nmt/fixtures/dotfiles.nix) ];
  tests = import ./nmt/dotfiles.nix;
}
# Every other instance defaults to tier = "full"; this is the only one that
# evaluates tiers.minimal's empty feature list through the harness.
// instance "nmt-minimal" {
  tier = "minimal";
  tests = import ./nmt/minimal.nix;
}
