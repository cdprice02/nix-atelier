# flakeModules.default beside mkConfigs: a Config declared through the module
# produces the same activation package as the same Config declared through
# mkConfigs, and the module's identity and shared-module rules hold. Pure
# eval: outPaths are computed, nothing is built.
{
  lib,
  inputs,
  mkEvalCheck,
  mkConfigsLib,
  flakeModuleFixtures,
  testIdentity,
  nixosHardwareStub,
  ...
}:
let
  viaMkConfigs = mkConfigsLib.mkConfigs {
    identity = {
      inherit (flakeModuleFixtures.identity)
        username
        name
        email
        github
        ;
    };
    configs = {
      home.equivalent.system = "x86_64-linux";
      darwin.equivalent.system = "aarch64-darwin";
      nixos.equivalent = {
        system = "x86_64-linux";
        hardwareModule = nixosHardwareStub;
      };
    };
  };
  viaModule = flakeModuleFixtures.outputs;

  # Identity and shared modules: only the specialArg and a module option are
  # read, so no Config is built.
  rules = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [ inputs.self.flakeModules.default ];
    systems = [ "x86_64-linux" ];
    atelier = {
      identity = testIdentity;
      sharedModules = [
        ./fixtures/state-version-home.nix
        { atelier.features.k8s.enable = true; }
      ];
      sharedSystemModules = [
        ./fixtures/state-version-system.nix
        { networking.hostName = "shared"; }
      ];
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
  };
  homeOf = name: rules.homeConfigurations.${name}.config;
  darwinOf = name: rules.darwinConfigurations.${name}.config;
  hmOf = name: (darwinOf name).home-manager.users.${testIdentity.username};
in
{
  flake-module-equivalence = mkEvalCheck "flake-module-equivalence" {
    home =
      viaModule.homeConfigurations.equivalent.activationPackage.outPath
      == viaMkConfigs.homeConfigurations.equivalent.activationPackage.outPath;
    darwin =
      viaModule.darwinConfigurations.equivalent.system.outPath
      == viaMkConfigs.darwinConfigurations.equivalent.system.outPath;
    nixos =
      viaModule.nixosConfigurations.equivalent.config.system.build.toplevel.outPath
      == viaMkConfigs.nixosConfigurations.equivalent.config.system.build.toplevel.outPath;
  };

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
