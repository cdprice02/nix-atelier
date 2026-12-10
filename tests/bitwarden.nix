# The bitwarden feature: the CLI wherever it is selected, the desktop app only
# with a GUI (Linux package, darwin cask), and nothing at all in a Config that
# leaves it out.
{
  lib,
  mkEvalCheck,
  mkFixture,
  tier,
  featuresOff,
  testIdentity,
  ...
}:
let
  configs = mkFixture {
    configs.home = {
      bw-minimal = {
        system = "x86_64-linux";
        modules = [ (tier "minimal") ];
      };
      bw-minimal-gui = {
        system = "x86_64-linux";
        gui.enable = true;
        modules = [ (tier "minimal") ];
      };
      bw-full.system = "x86_64-linux";
      bw-full-gui = {
        system = "x86_64-linux";
        gui.enable = true;
      };
      bw-full-excluded = {
        system = "x86_64-linux";
        gui.enable = true;
        modules = [ (featuresOff [ "bitwarden" ]) ];
      };
    };
    configs.darwin = {
      bw-darwin.system = "aarch64-darwin";
      bw-darwin-excluded = {
        system = "aarch64-darwin";
        modules = [ (featuresOff [ "bitwarden" ]) ];
      };
    };
  };
  names = map (p: p.pname or p.name);
  home = name: names configs.homeConfigurations.${name}.config.home.packages;
  darwinHm =
    name:
    names
      configs.darwinConfigurations.${name}.config.home-manager.users.${testIdentity.username}.home.packages;
  casks = name: map (c: c.name) configs.darwinConfigurations.${name}.config.homebrew.casks;
  hasAny = builtins.any (lib.hasInfix "bitwarden");
in
{
  bitwarden = mkEvalCheck "bitwarden" {
    minimal-has-none = !(hasAny (home "bw-minimal"));
    minimal-gui-has-none = !(hasAny (home "bw-minimal-gui"));
    excluded-has-none = !(hasAny (home "bw-full-excluded"));
    full-has-cli = builtins.elem "bitwarden-cli" (home "bw-full");
    full-headless-skips-desktop = !(builtins.elem "bitwarden-desktop" (home "bw-full"));
    full-gui-has-cli = builtins.elem "bitwarden-cli" (home "bw-full-gui");
    full-gui-has-desktop = builtins.elem "bitwarden-desktop" (home "bw-full-gui");
    darwin-has-cli = builtins.elem "bitwarden-cli" (darwinHm "bw-darwin");
    darwin-has-cask = builtins.elem "bitwarden" (casks "bw-darwin");
    darwin-excluded-has-no-cli = !(hasAny (darwinHm "bw-darwin-excluded"));
    darwin-excluded-has-no-cask = !(builtins.elem "bitwarden" (casks "bw-darwin-excluded"));
  };
}
