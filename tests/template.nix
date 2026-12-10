# templates/default/flake.nix, called directly the way a consumer's flake
# would call it (nix-atelier = self stands in for the flake input), so a
# stale option name fails here without a `nix flake init` round trip.
{
  self,
  inputs,
  lib,
  mkEvalCheck,
  testIdentity,
  nixosHardwareStub,
  ...
}:
let
  outputs = (import ../templates/default/flake.nix).outputs {
    inherit self;
    inherit (inputs) flake-parts;
    nix-atelier = self;
  };
  # The `work` config wires machines/work.nix through `modules`, the path a
  # consumer's own machine module takes.
  work = outputs.homeConfigurations.work.config;
  hasPackage = name: builtins.any (p: (p.pname or p.name or "") == name) work.home.packages;
  gitUser = work.programs.git.settings.user;
  laptop = outputs.darwinConfigurations.laptop.config;

  # The framework sets no stateVersion: a Config that leaves it out fails
  # when the value is read, instead of silently taking a default.
  bare = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [ self.flakeModules.default ];
    systems = [ "x86_64-linux" ];
    atelier = {
      identity = testIdentity;
      configs = {
        home.bare.system = "x86_64-linux";
        darwin.bare.system = "aarch64-darwin";
        nixos.bare = {
          system = "x86_64-linux";
          hardwareModule = nixosHardwareStub;
        };
      };
    };
  };
  fails = value: !(builtins.tryEval (builtins.deepSeq value value)).success;
in
{
  template-default = mkEvalCheck "template-default" {
    dispatches-configs =
      builtins.attrNames outputs.homeConfigurations == [
        "full"
        "work"
      ]
      && builtins.attrNames outputs.darwinConfigurations == [ "laptop" ];
  };

  template-state-version = mkEvalCheck "template-state-version" {
    home-sets-it = work.home.stateVersion == "26.11";
    darwin-system-sets-it = laptop.system.stateVersion == 6;
    darwin-home-sets-it = laptop.home-manager.users.yourusername.home.stateVersion == "26.11";
    home-required = fails bare.homeConfigurations.bare.config.home.stateVersion;
    darwin-required = fails bare.darwinConfigurations.bare.config.system.stateVersion;
    nixos-required = fails bare.nixosConfigurations.bare.config.system.stateVersion;
  };

  template-machine-module = mkEvalCheck "template-machine-module" {
    machine-package = hasPackage "hello";
    machine-session-variable =
      (work.home.sessionVariables.MY_WORK_ONLY_VAR or null) == "some-machine-specific-value";
    git-name-overridden = (gitUser.name or null) == "Your Work Name";
    git-email-overridden = (gitUser.email or null) == "you@work.example.com";
    feature-disabled-in-module = !work.atelier.features.k8s.enable;
  };

  # The framework's own eval-all recipe runs the script the template ships,
  # so the consumer's copy is exercised here and cannot drift.
  template-eval-script = mkEvalCheck "template-eval-script" {
    framework-recipe-runs-it = lib.hasInfix "templates/default/scripts/eval-configs.sh" (
      builtins.readFile ../justfile
    );
  };
}
