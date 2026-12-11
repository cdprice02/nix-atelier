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

  # Each Config is built once: a function call is not memoized, so the
  # evaluations a section reads are bound to attributes below and shared.
  configOf =
    {
      system,
      gui,
      modules,
    }:
    (mkHomeConfig {
      inherit system user gui;
      modules = extraModules ++ modules;
    }).config;
  packagesOf = config: config.home.packages;
  installersOf = config: map (spec: spec.binary) config.atelier.nativeInstallers;

  # Packages and installers of the Configs built from `modules`, over every
  # system and for the desktop on and off.
  measureWith =
    modules: systemsToBuild:
    lib.genAttrs [ "off" "on" ] (
      desktop:
      let
        configs = map (
          system:
          configOf {
            inherit system modules;
            gui = desktop == "on";
          }
        ) systemsToBuild;
      in
      {
        packages = lib.concatMap packagesOf configs;
        installers = lib.unique (lib.concatMap installersOf configs);
      }
    );

  base = measureWith [ { atelier.tier = "minimal"; } ] systems;
  baseNames = lib.mapAttrs (_: m: map identity m.packages) base;
  beyondBase =
    desktop: packages: lib.filter (p: !(lib.elem (identity p) baseNames.${desktop})) packages;

  # A feature is measured with the desktop off and on, since some add
  # packages only alongside a GUI; each is compared with the base at the
  # same desktop setting, so the Desktop section keeps its own packages.
  featureSection =
    name:
    let
      d = declarations.${name};
      measured = measureWith [
        { atelier.tier = "minimal"; }
        { atelier.features.${name}.enable = true; }
        d.exercise
      ] (lib.filter (system: !(lib.elem system d.unsupported)) systems);
    in
    {
      title = "`${name}`";
      intro = "${capitalize d.description}.${lib.optionalString d.optIn " Opt-in: in no tier."}";
      packages = lib.concatMap (desktop: beyondBase desktop measured.${desktop}.packages) [
        "off"
        "on"
      ];
      installers = lib.subtractLists base.off.installers measured.off.installers;
    };
in
[
  {
    title = "Always on";
    intro = "Installed by every Config, whatever its tier.";
    inherit (base.off) packages installers;
  }
]
++ map featureSection (lib.attrNames declarations)
++ [
  {
    title = "Desktop";
    intro = "Installed when `atelier.gui.enable` is on.";
    packages = beyondBase "off" base.on.packages;
  }
]
