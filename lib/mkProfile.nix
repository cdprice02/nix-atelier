# The profile compositor, extracted from flake.nix: produces
# the ordered module list for a config. Owns the tier registry too
# (features.nix -> tiers), the one place it's computed -- lib/mkConfigs.nix
# imports both mkProfile and tiers from here instead of each keeping its own
# copy of the tier derivation.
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
  # Feature name -> modules from flake inputs, imported only when that
  # feature is selected: such a module can set config just by being imported
  # (nix-index-database's turns on programs.nix-index).
  featureInputModules ? { },
  # Default source of each atelier.dotfiles entry, by name, handed to the
  # modules that declare an entry as the `dotfileInputs` module argument.
  dotfileInputs ? { },
}:
let
  # features.nix: name -> module path registry. core/env aren't in it:
  # they're an always-on prefix mkProfile adds unconditionally, not a
  # selectable feature. tiers is derived from that same registry, so a new
  # feature joins `full` automatically and there is no second list to keep
  # in sync. An `optIn` feature is the exception: only `features.extra`
  # selects it.
  features = import ../modules/features.nix;
  tiers = {
    minimal = [ ];
    full = builtins.filter (n: !(featureOptIn features.${n})) (builtins.attrNames features);
  };

  # A features.nix entry is either a bare path or an attrset
  # { module; unsupported; } (see that file's own comment). These two
  # accessors are the only place that shape distinction is unwrapped.
  featureModule = f: if builtins.isAttrs f then f.module else f;
  featureUnsupported = f: if builtins.isAttrs f then (f.unsupported or [ ]) else [ ];
  featureOptIn = f: builtins.isAttrs f && (f.optIn or false);
  # System-level half of a feature: { darwin = <path>; nixos = <path>; }, for
  # what Home Manager cannot do (a root daemon, a Homebrew cask). A kind with
  # no entry gets nothing, which is how a feature declares itself a no-op
  # there.
  featureSystemModule =
    f: kind: if builtins.isAttrs f then (f.system or { }).${kind} or null else null;

  # Home Manager module a feature adds only to Linux configs with a GUI.
  featureGuiLinuxModule = f: if builtins.isAttrs f then (f.gui or { }).linux or null else null;

  # The single resolution of which features a config gets, shared by mkProfile
  # (Home Manager half) and mkSystemModules (system half) so the two cannot
  # disagree about tier, extra, exclude, or platform filtering.
  selectFeatures =
    {
      tier,
      system,
      userData,
      featuresOverride,
    }:
    let
      resolveFeature =
        name:
        featuresOverride.${name} or (throw ''
          unknown feature "${name}": valid features: ${builtins.concatStringsSep ", " (builtins.attrNames featuresOverride)}
        '');
      # Tier defaults plus the caller's extraFeatures (features.extra in a
      # mkConfigs call), deduplicated (a name in both is not an error: the
      # module system already dedupes imports by file, so this has always
      # been silently fine -- unique here just avoids resolving the same
      # name twice). excludeFeatures (features.exclude) is the inverse
      # escape hatch: names to drop regardless of where they came from,
      # and also how a machine silences the unsupported-platform warning
      # for a feature it was never going to use anyway.
      requestedNames = lib.unique (
        (tiers.${tier} or (throw "unknown tier \"${tier}\"")) ++ (userData.extraFeatures or [ ])
      );
      keptNames = lib.subtractLists (userData.excludeFeatures or [ ]) requestedNames;

      supportedOn = name: !(builtins.elem system (featureUnsupported (resolveFeature name)));
    in
    {
      inherit resolveFeature;
      usableNames = builtins.filter supportedOn keptNames;
      skippedNames = builtins.filter (n: !(supportedOn n)) keptNames;
    };
in
{
  inherit tiers;

  # kind : "darwin" | "nixos"
  # The system-level modules of every selected feature, in feature order.
  # Takes the same tier/system/userData as mkProfile, so a call site passes
  # one set of arguments to both.
  mkSystemModules =
    {
      kind,
      tier,
      system,
      userData,
      featuresOverride ? features,
    }:
    let
      selected = selectFeatures {
        inherit
          tier
          system
          userData
          featuresOverride
          ;
      };
    in
    lib.concatMap (
      n:
      lib.optional (featureSystemModule (selected.resolveFeature n) kind != null) (
        featureSystemModule (selected.resolveFeature n) kind
      )
    ) selected.usableNames;

  # tier    : "minimal" | "full"
  # withGui : bool: gui module auto-selected from system
  # featuresOverride defaults to the real top-level `features` registry, so
  # every real call site (mkConfigs' three kind-builders, the nmt harness) is
  # unaffected; the platform-filtering check exercises a synthetic
  # unsupported feature by overriding it, without adding test-only noise to
  # the real, shipped registry. userData has no default: every real and test
  # call site already passes it explicitly, and a default here would need to
  # close over an identity this file has no business owning.
  mkProfile =
    {
      tier,
      withGui,
      system,
      userData,
      featuresOverride ? features,
    }:
    let
      inherit
        (selectFeatures {
          inherit
            tier
            system
            userData
            featuresOverride
            ;
        })
        resolveFeature
        usableNames
        skippedNames
        ;

      featureMods = lib.concatMap (
        n: [ (featureModule (resolveFeature n)) ] ++ (featureInputModules.${n} or [ ])
      ) usableNames;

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
          ++ lib.concatMap (
            n:
            lib.optional (featureGuiLinuxModule (resolveFeature n) != null) (
              featureGuiLinuxModule (resolveFeature n)
            )
          ) usableNames
        else
          [ ../modules/gui-darwin.nix ];
    in
    lib.warnIf (skippedNames != [ ])
      ''
        Skipping features unsupported on ${system}: ${lib.concatStringsSep ", " skippedNames}.
        Add them to features.exclude in your mkConfigs call to silence this.
      ''
      (
        [
          ../modules/atelier-lib.nix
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
          ../modules/secrets-sops.nix
          caretModule
        ]
        ++ featureMods
        ++ privateMods
        ++ guiMods
      );
}
