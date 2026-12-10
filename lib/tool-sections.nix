# Attributes packages to what installs them, for docs/tools.md: the always-on
# base, each feature, and the desktop. Each section is measured by building a
# real Config and subtracting the base, so it cannot disagree with what the
# modules install, and a new feature gets its own section with no edit here.
{
  lib,
  # builders.mkHomeConfig, the same constructor the flake module uses
  mkHomeConfig,
  user,
  systems,
  declarations,
  extraModules,
}:
let
  capitalize = s: lib.toUpper (lib.substring 0 1 s) + lib.substring 1 (lib.stringLength s) s;
  identity = p: p.pname or p.name;

  packagesOf =
    {
      system,
      gui,
      modules,
    }:
    (mkHomeConfig {
      inherit system user gui;
      modules = extraModules ++ modules;
    }).config.home.packages;

  across = pick: lib.concatMap pick systems;

  # The minimal tier, with the desktop on or off.
  baseFor =
    gui:
    across (
      system:
      packagesOf {
        inherit system gui;
        modules = [ { atelier.tier = "minimal"; } ];
      }
    );
  beyondBase =
    gui: packages:
    let
      baseNames = map identity (baseFor gui);
    in
    lib.filter (p: !(lib.elem (identity p) baseNames)) packages;

  # A feature is measured with the desktop off and on, since some add
  # packages only alongside a GUI; each is compared with the base at the
  # same desktop setting, so the Desktop section keeps its own packages.
  featureSection =
    name:
    let
      d = declarations.${name};
      withFeature =
        gui:
        across (
          system:
          lib.optionals (!(lib.elem system d.unsupported)) (packagesOf {
            inherit system gui;
            modules = [
              { atelier.tier = "minimal"; }
              { atelier.features.${name}.enable = true; }
              d.exercise
            ];
          })
        );
    in
    {
      title = "`${name}`";
      intro = "${capitalize d.description}.${lib.optionalString d.optIn " Opt-in: in no tier."}";
      packages = lib.concatMap (gui: beyondBase gui (withFeature gui)) [
        false
        true
      ];
    };
in
[
  {
    title = "Always on";
    intro = "Installed by every Config, whatever its tier.";
    packages = baseFor false;
  }
]
++ map featureSection (lib.attrNames declarations)
++ [
  {
    title = "Desktop";
    intro = "Installed when `atelier.gui.enable` is on.";
    packages = beyondBase false (baseFor true);
  }
]
