# The profile compositor: produces the ordered module list for a config.
# Features come from lib/features.nix; lib/mkConfigs.nix imports mkProfile,
# the tier sets and the system halves from here.
#
# isLinux/sopsNixModule/caretModule are dependencies, not owned here: isLinux
# is lib/systems.nix's concern (which systems count as Linux), and the sops-
# nix/caret modules are flake inputs' own outputs, threaded in by whichever
# caller actually has them (flake.nix, via lib/mkConfigs.nix).
{
  lib,
  isLinux,
  sopsNixModule,
  caretModule,
  # Feature name -> modules from flake inputs, imported with the feature
  # declaration (nix-index-database's). Such a module can set config just by
  # being imported, so the feature's `always` half undoes that while the
  # feature is off.
  featureInputModules ? { },
  # Default source of each atelier.dotfiles entry, by name, handed to the
  # modules that declare an entry as the `dotfileInputs` module argument.
  dotfileInputs ? { },
}:
let
  featuresLib = import ./features.nix { inherit lib; };
  inherit (featuresLib) declarations tiers;

  featureNames = builtins.attrNames declarations;

  # features.extra and features.exclude, until mkConfigs is deleted, are
  # enables: a default priority, so a Config's own `atelier.features.<name>`
  # setting wins. A name in both is dropped, as exclude always won.
  enableDefaults =
    userData:
    let
      extra = userData.extraFeatures or [ ];
      exclude = userData.excludeFeatures or [ ];
      known =
        name:
        declarations ? ${name}
        || throw ''
          unknown feature "${name}": valid features: ${builtins.concatStringsSep ", " featureNames}
        '';
    in
    assert builtins.all known (extra ++ exclude);
    lib.genAttrs (lib.unique (extra ++ exclude)) (name: {
      enable = lib.mkDefault (!(builtins.elem name exclude));
    });
in
{
  inherit tiers;
  inherit (featuresLib) declarations systemModules mkFeature;

  # tier    : "minimal" | "full"
  # withGui : bool: gui module auto-selected from system
  # userData has no default: every real and test call site already passes it
  # explicitly, and a default here would need to close over an identity this
  # file has no business owning.
  mkProfile =
    {
      tier,
      withGui,
      system,
      userData,
    }:
    let
      featureMods = lib.concatMap (
        n: [ declarations.${n}.module ] ++ (featureInputModules.${n} or [ ])
      ) featureNames;

      # Absolute paths to private, machine-specific modules outside this
      # repo: a string absolute path imports to a real module, and relative
      # imports inside it resolve against the real filesystem. Resolving an
      # absolute path outside the flake's own source needs --impure on
      # whichever real switch/build actually sets this field; the schema
      # itself (mkConfigs's features.extraModulePaths) doesn't require it.
      # A module inside the consumer's own flake needs neither: see
      # templates/default's extraConfig.imports. Empty by default.
      privateMods = map import (userData.extraModulePaths or [ ]);

      guiMods =
        if !withGui then
          [ ]
        else if isLinux system then
          [ ../modules/gui-linux.nix ]
        else
          [ ../modules/gui-darwin.nix ];
    in
    [
      ../modules/atelier-lib.nix
      ../modules/atelier.nix
      {
        atelier = {
          tier = lib.mkDefault tier;
          gui.enable = lib.mkDefault withGui;
          features = enableDefaults userData;
        };
      }
      ../modules/core/home.nix
      ../modules/core/shell.nix
      ../modules/core/ssh.nix
      ../modules/core/git.nix
      ../modules/core/packages.nix
      ../modules/env.nix
      ../modules/machine.nix
      ../modules/doctor.nix
      ../modules/dotfiles.nix
      { _module.args.dotfileInputs = dotfileInputs; }
      sopsNixModule
      caretModule
    ]
    ++ featureMods
    ++ privateMods
    ++ guiMods;
}
