# Pure-Nix generator for docs/configs.md, consumed by parts/docs.nix's
# `packages.<system>.docs-*` (buildable, for `just docs`) and
# `checks.<system>.docs-drift` (fails CI if the committed file disagrees).
#
# The page is only enumerable facts, read from the same data the flake builds
# its Configs from, so it cannot disagree with them. Anything a human writes
# about choosing or composing Configs lives in README, ARCHITECTURE and
# docs/setup, never in this file.
{
  lib,
  # The one definition of the homeConfigurations naming scheme
  # (lib/systems.nix), shared with parts/configs.nix, so this table cannot
  # disagree with the real homeConfigurations attrset.
  mkHomeConfigName,
  linuxArches,
  allArches,
}:
{
  # tier name -> the features that tier turns on
  tiers,
  # feature name -> declaration; read for `optIn`
  declarations,
  # One { name, tier, gui, system } per real darwin Config.
  darwinConfigs,
}:
let
  codeList = names: lib.concatMapStringsSep ", " (n: "`${n}`") names;
  yesNo = b: if b then "yes" else "no";

  # Tiers are an unordered attrset; fewest features first reads as the
  # bootstrap-to-daily-driver progression.
  tierNames = lib.sort (
    a: b:
    lib.length tiers.${a} < lib.length tiers.${b}
    || (lib.length tiers.${a} == lib.length tiers.${b} && a < b)
  ) (lib.attrNames tiers);

  tierLine =
    name: "- \`${name}\`: ${if tiers.${name} == [ ] then "no features" else codeList tiers.${name}}";

  optInFeatures = lib.attrNames (lib.filterAttrs (_: d: d.optIn) declarations);

  row = cells: "| " + lib.concatStringsSep " | " cells + " |\n";

  homeConfigRows = lib.concatStrings (
    lib.concatMap (
      tierName:
      lib.concatMap
        (
          gui:
          map (
            arch:
            row [
              "\`${mkHomeConfigName tierName gui arch}\`"
              "\`${tierName}\`"
              (yesNo gui)
              "\`${arch}\`"
            ]
          ) linuxArches
        )
        [
          false
          true
        ]
    ) tierNames
  );

  darwinConfigRows = lib.concatStrings (
    map (
      c:
      row [
        "\`${c.name}\`"
        "\`${c.tier}\`"
        (yesNo c.gui)
        "\`${c.system}\`"
      ]
    ) (lib.sort (a: b: a.name < b.name) darwinConfigs)
  );

  configsMd = ''
    # Configs

    Generated from the Configs this repo builds: run `just docs` after adding
    a feature or changing a tier.

    ## Axes

    ```text
    tier    : ${lib.concatStringsSep " | " tierNames}
    gui     : false | true
    system  : ${lib.concatStringsSep " | " allArches}
    ```

    Tiers and the features each turns on:

    ${lib.concatStringsSep "\n" (map tierLine tierNames)}

    Opt-in features, in no tier: ${if optInFeatures == [ ] then "none" else codeList optInFeatures}.

    ## homeConfigurations

    | Config | Tier | GUI | System |
    |--------|------|-----|--------|
    ${homeConfigRows}
    ## darwinConfigurations

    | Config | Tier | GUI | System |
    |--------|------|-----|--------|
    ${darwinConfigRows}'';

  # Collapse trailing blank lines down to exactly one final newline.
  dropTrailingEmpty =
    lines: if lines == [ ] || lib.last lines != "" then lines else dropTrailingEmpty (lib.init lines);
  normalizeTrailing =
    s: lib.concatStringsSep "\n" (dropTrailingEmpty (lib.splitString "\n" s)) + "\n";
in
{
  configsMd = normalizeTrailing configsMd;
}
