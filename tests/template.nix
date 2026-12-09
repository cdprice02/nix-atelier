# templates/default/flake.nix, called directly the way a consumer's flake
# would call it (nix-atelier = self stands in for the flake input), so a
# stale field name fails here without a `nix flake init` round trip.
{ self, mkEvalCheck, ... }:
let
  outputs = (import ../templates/default/flake.nix).outputs {
    self = ../templates/default;
    nix-atelier = self;
  };
  # The `work` config wires machines/work.nix through extraConfig.imports,
  # the path a consumer's own machine module takes.
  work = outputs.homeConfigurations.work.config;
  hasPackage = name: builtins.any (p: (p.pname or p.name or "") == name) work.home.packages;
  gitUser = work.programs.git.settings.user;
in
{
  template-default = mkEvalCheck "template-default" {
    dispatches-full-and-work =
      builtins.attrNames outputs.homeConfigurations == [
        "full"
        "work"
      ];
  };

  template-machine-module = mkEvalCheck "template-machine-module" {
    machine-package = hasPackage "hello";
    machine-session-variable =
      (work.home.sessionVariables.MY_WORK_ONLY_VAR or null) == "some-machine-specific-value";
    git-name-overridden = (gitUser.name or null) == "Your Work Name";
    git-email-overridden = (gitUser.email or null) == "you@work.example.com";
  };
}
