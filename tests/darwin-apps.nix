# Every darwin Config gets copied `.app` bundles, whatever its stateVersion:
# Home Manager's linkApps default would otherwise leave an older Config with a
# symlinked apps directory, which Spotlight and the Dock treat poorly. A Config
# can still override the defaults.
{
  lib,
  inputs,
  mkEvalCheck,
  mkFixture,
  testIdentity,
  ...
}:
let
  stateVersion = version: { home.stateVersion = lib.mkForce version; };
  configs = mkFixture {
    configs.darwin.apps-old = {
      system = "aarch64-darwin";
      modules = [ (stateVersion "24.05") ];
    };
    configs.darwin.apps-new = {
      system = "aarch64-darwin";
      modules = [ (stateVersion "26.11") ];
    };
    configs.darwin.apps-linked = {
      system = "aarch64-darwin";
      modules = [
        (stateVersion "24.05")
        {
          targets.darwin.copyApps.enable = false;
          targets.darwin.linkApps.enable = true;
        }
      ];
    };
  };
  hm = name: configs.darwinConfigurations.${name}.config.home-manager.users.${testIdentity.username};
  copied = name: (hm name).targets.darwin.copyApps.enable;
  linked = name: (hm name).targets.darwin.linkApps.enable;
  activationNames = name: builtins.attrNames (hm name).home.activation;
  systemActivation =
    name: configs.darwinConfigurations.${name}.config.system.activationScripts.postActivation.text;
in
{
  darwin-copied-apps = mkEvalCheck "darwin-copied-apps" {
    old-state-version-copies = copied "apps-old";
    old-state-version-does-not-link = !(linked "apps-old");
    new-state-version-copies = copied "apps-new";
    new-state-version-does-not-link = !(linked "apps-new");
    config-can-override-copy = !(copied "apps-linked");
    config-can-override-link = linked "apps-linked";
    no-trampoline-input = !(inputs ? mac-app-util);
    no-trampoline-home-activation = !(builtins.elem "trampolineApps" (activationNames "apps-old"));
    no-trampoline-system-activation = !(lib.hasInfix "mac-app-util" (systemActivation "apps-old"));
  };
}
