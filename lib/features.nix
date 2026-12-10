# Loads every feature declaration in modules/features/ and derives from them
# the tier sets and the system halves. A feature is one file, one declaration:
# adding the file adds the feature, with no second list to keep in sync.
#
# A declaration file is `{ lib, mkFeature }: mkFeature { ... }`; see mkFeature
# below for the fields. The declaration it returns is
#   { name; description; optIn; unsupported; module; system.{darwin,nixos}; }
# where `module` is the Home Manager module that declares
# `atelier.features.<name>.enable` and the feature's own options, and each
# `system` entry is a nix-darwin or NixOS module gated on that same option.
# A hand-written declaration of that shape is valid; the feature contract
# check holds both kinds to the same rules.
{ lib }:
let
  featuresDir = ../modules/features;

  # Which features a tier turns on by default. The one place tier membership
  # is defined: both the enable default and the exported tier sets read it.
  tierDefaults = {
    minimal = _: false;
    full = declaration: !declaration.optIn;
  };

  # Declares one feature. `name` is the file name, so it cannot disagree with
  # where the declaration lives.
  #
  #   description : what the feature provides, as a noun phrase
  #   optIn       : left out of every tier's defaults when true
  #   unsupported : systems the feature cannot build on; enabling it there
  #                 fails an assertion, and tier defaults skip it
  #   options     : the feature's own options, placed under
  #                 atelier.features.<name> (attrset, or a function of the
  #                 module arguments)
  #   home        : function of the Home Manager module arguments plus `cfg`
  #                 (this feature's options); its config applies when enabled
  #   always      : same shape as home, applied whether or not enabled, for
  #                 undoing what an imported flake-input module does on import
  #   modules     : extra Home Manager modules imported with the feature
  #   exercise    : Home Manager config that makes enabling the feature change
  #                 something, for a feature that does nothing until set up;
  #                 the contract check applies it when it enables the feature
  #   darwin/nixos: config of the system half, applied when the feature is
  #                 enabled for the Home Manager user (attrset, or a function
  #                 of the system module arguments)
  mkFeature =
    name:
    {
      description,
      optIn ? false,
      unsupported ? [ ],
      options ? { },
      home ? _: { },
      always ? _: { },
      modules ? [ ],
      darwin ? null,
      nixos ? null,
      exercise ? { },
    }:
    let
      resolve = f: args: if lib.isFunction f then f args else f;

      # The module system hands a function only the arguments it declares,
      # so the module declares everything the framework supplies to every
      # Home Manager module; a feature's `home` and `options` take what they
      # name from them.
      moduleArgs = lib.genAttrs [
        "config"
        "lib"
        "pkgs"
        "options"
        "user"
        "atelierLib"
        "dotfileInputs"
      ] (_: false);

      module = lib.setFunctionArgs (
        args:
        let
          inherit (args) config lib pkgs;
          cfg = config.atelier.features.${name};
          withCfg = args // {
            inherit cfg;
          };
          supported = !(builtins.elem pkgs.stdenv.hostPlatform.system unsupported);
        in
        {
          imports = modules;

          options.atelier.features.${name} = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = tierDefaults.${config.atelier.tier} { inherit optIn; } && supported;
              defaultText = lib.literalMD "whether the `atelier.tier` includes this feature, and the system supports it";
              description = "Whether to enable ${description}.";
            };
          }
          // resolve options args;

          config = lib.mkMerge [
            {
              assertions = [
                {
                  assertion = !(cfg.enable && !supported);
                  message = "atelier.features.${name} is not supported on ${pkgs.stdenv.hostPlatform.system}: it cannot be enabled there.";
                }
              ];
            }
            (always withCfg)
            (lib.mkIf cfg.enable (home withCfg))
          ];
        }
      ) moduleArgs;

      # Reads the Home Manager user's own enable, so one option drives both
      # halves and a per-config override reaches the system half too.
      systemHalf =
        half:
        {
          config,
          user,
          pkgs,
          ...
        }:
        {
          config = lib.mkIf config.home-manager.users.${user.username}.atelier.features.${name}.enable (
            resolve half { inherit config user pkgs; }
          );
        };
    in
    {
      inherit
        name
        description
        optIn
        unsupported
        exercise
        module
        ;
      system =
        lib.optionalAttrs (darwin != null) { darwin = systemHalf darwin; }
        // lib.optionalAttrs (nixos != null) { nixos = systemHalf nixos; };
    };

  declarations =
    lib.mapAttrs'
      (
        file: _:
        let
          name = lib.removeSuffix ".nix" file;
        in
        lib.nameValuePair name (
          import (featuresDir + "/${file}") {
            inherit lib;
            mkFeature = mkFeature name;
          }
        )
      )
      (
        lib.filterAttrs (file: type: type == "regular" && lib.hasSuffix ".nix" file) (
          builtins.readDir featuresDir
        )
      );

  tiers = lib.mapAttrs (
    _: includes: builtins.filter (n: includes declarations.${n}) (builtins.attrNames declarations)
  ) tierDefaults;
in
{
  inherit declarations tiers mkFeature;

  # The system-level modules of every feature, in name order: each is inert
  # unless the Home Manager user enables its feature.
  systemModules =
    kind:
    lib.concatMap (
      n: lib.optional (declarations.${n}.system ? ${kind}) declarations.${n}.system.${kind}
    ) (builtins.attrNames declarations);
}
