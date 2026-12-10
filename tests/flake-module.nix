# flakeModules.default's identity and shared-module rules. Pure eval: nothing
# is built.
{
  lib,
  mkEvalCheck,
  mkFixture,
  testIdentity,
  ...
}:
let
  # Identity and shared modules: only the specialArg and a module option are
  # read, so no Config is built.
  rules = mkFixture {
    sharedModules = [ { atelier.features.k8s.enable = true; } ];
    sharedSystemModules = [ { networking.hostName = "shared"; } ];
    configs = {
      home.plain.system = "x86_64-linux";
      home.renamed = {
        system = "x86_64-linux";
        identity.username = "other";
      };
      darwin.plain.system = "aarch64-darwin";
      darwin.renamed = {
        system = "aarch64-darwin";
        identity.name = "Other Name";
        systemModules = [ { networking.computerName = "own"; } ];
      };
    };
  };
  homeOf = name: rules.homeConfigurations.${name}.config;
  darwinOf = name: rules.darwinConfigurations.${name}.config;
  hmOf = name: (darwinOf name).home-manager.users.${testIdentity.username};
in
{
  flake-module-rules = mkEvalCheck "flake-module-rules" {
    identity-flake-level = (homeOf "plain").home.username == testIdentity.username;
    identity-config-override = (homeOf "renamed").home.username == "other";
    identity-override-field = (hmOf "renamed").programs.git.settings.user.name == "Other Name";
    identity-override-stays-local = (hmOf "plain").programs.git.settings.user.name == testIdentity.name;
    shared-modules-apply = lib.all (name: (homeOf name).atelier.features.k8s.enable) [
      "plain"
      "renamed"
    ];
    shared-modules-reach-darwin-home = (hmOf "plain").atelier.features.k8s.enable;
    shared-system-modules-apply = (darwinOf "plain").networking.hostName == "shared";
    system-modules-add-to-shared = (darwinOf "renamed").networking.computerName == "own";
    gui-defaults-on-darwin = (hmOf "plain").atelier.gui.enable;
    gui-defaults-off-on-home = !(homeOf "plain").atelier.gui.enable;
  };
}
