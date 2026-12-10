# Pure-Nix generator for docs/profiles.md, consumed by parts/docs.nix's
# `packages.<system>.docs-*` (buildable, for `just docs`) and
# `checks.<system>.docs-drift` (fails CI if the committed file disagrees).
# No fallback bash/python script; matches this repo's own "Nix is the only
# path" rule (CLAUDE.md).
#
# Prose sections (profile-choosing guidance, "Customizing your machine", the
# Module composition table) are literal strings here, not derived from data.
# They're editorial content, not enumerable facts. Once a doc is
# generated, ALL edits go through its generator, including these "hand
# maintained" parts: editing the committed docs/*.md directly gets
# overwritten on the next `just docs` / CI regeneration.
{
  lib,
  # The one, single definition of the homeConfigurations naming scheme
  # (lib/systems.nix): calling it directly here, the same function
  # flake.nix's own matrix construction calls, means this table can no
  # longer disagree with the real homeConfigurations attrset; there is
  # nothing left to reconcile with an eval-time throw.
  mkHomeConfigName,
  linuxArches,
}:
{
  tiers,
  darwinConfigNames,
}:
let
  # ═══════════════════════════════════════════════════════════════════════
  # docs/profiles.md
  # ═══════════════════════════════════════════════════════════════════════
  # Editorial ordering (bootstrap-complexity progression), not attrNames'
  # arbitrary sort. Genuinely hand-authored, not derivable from tiers (an
  # unordered attrset): still validated against its real keys below, since
  # that's a real check (a renamed/removed tier), just not one a shared
  # function could eliminate the way homeConfigNamesOk/darwinNamesOk
  # were eliminated below.
  tierOrder = [
    "minimal"
    "full"
  ];
  tierOrderOk =
    lib.throwIf (lib.sort lib.lessThan tierOrder != lib.sort lib.lessThan (lib.attrNames tiers))
      "docs-gen.nix: tierOrder (${toString tierOrder}) doesn't match tiers' keys (${toString (lib.attrNames tiers)}); update tierOrder"
      true;

  describeHomeConfig =
    tierName: gui:
    let
      base = if tierName == "minimal" then "core only" else "core + every feature";
    in
    base + (lib.optionalString gui " + gui-linux");

  useForHomeConfig =
    tierName: gui:
    if tierName == "minimal" && !gui then
      "Bootstrap or low-resource machine"
    else if tierName == "minimal" && gui then
      "Minimal desktop Linux"
    else if gui then
      "Full desktop Linux"
    else
      "Full dev environment: Linux / WSL2";

  homeProfileRow =
    tierName: gui: arch:
    let
      name = mkHomeConfigName tierName gui arch;
    in
    "| \`${name}\` | ${describeHomeConfig tierName gui} | ${useForHomeConfig tierName gui} |\n";
  homeProfileRows = lib.concatStrings (
    lib.concatMap (
      tierName:
      lib.concatMap (gui: map (arch: homeProfileRow tierName gui arch) linuxArches) [
        false
        true
      ]
    ) tierOrder
  );

  # Reads darwinConfigNames directly rather than a hardcoded parallel
  # list reconciled by a throw: this table cannot render a name that
  # doesn't exist in the real darwinConfigurations, because it never had its
  # own idea of what the names are.
  darwinProfileRow = name: "| \`${name}\` | macOS (Apple Silicon) |\n";
  darwinProfileRows = lib.concatStrings (
    map darwinProfileRow (lib.sort lib.lessThan darwinConfigNames)
  );

  profilesMd =
    assert tierOrderOk;
    ''
      # Profiles

      ## Choosing a profile

      Every profile is `tier` (`minimal` or `full`) crossed with `gui` (on or
      off) crossed with CPU architecture. There's no third axis to reason
      about, and nothing to configure beyond that: `full` is every feature this
      repo has, `minimal` is none of them.

      **New machine?** Start with `minimal` to bootstrap quickly: it installs
      only the base tools needed to get Nix and home-manager working. Once
      stable, switch to `full` for the complete dev toolchain.

      **Daily driver?** Use `full`: Rust, Node, Python, AWS, Kubernetes, tmux,
      Claude Code, and everything else in `modules/features/`.

      **Desktop Linux?** Add `-gui`: adds Obsidian, Alacritty, and VS Code.

      **macOS?** Use `full-darwin` (Apple Silicon): GUI is always included on
      Darwin, and there is no `minimal` Mac config.

      ---

      Profiles are composed from three axes by `lib/builders.nix`. You
      never manually list modules.

      ```text
      tier    : ${lib.concatStringsSep " | " tierOrder}
      gui     : false | true  (auto-selects gui-linux or gui-darwin)
      system  : x86_64-linux | aarch64-linux | aarch64-darwin
      ```

      `tier` expands into a set of named features: `minimal` is `[]`, `full` is
      every feature in `modules/features/` except the opt-in ones, so a new
      feature joins `full` automatically with no list to maintain. A Config
      sets `atelier.features.<name>.enable` in its `modules` to add or drop a
      feature: see `templates/default/flake.nix`.

      ## Module composition

      Hand-maintained, not generated (below the per-profile tables).

      | Module | Included when |
      |--------|--------------|
      | `core/*.nix` | always |
      | `env.nix` | always |
      | every `features/*.nix` | tier = full (unless opt-in), or `atelier.features.<name>.enable = true` |
      | the Config's own `modules` | always (private, machine-specific modules) |
      | `gui.nix` | Shared GUI settings and the `atelier.gui.defaultBrowser` option; imported by both files below |
      | `gui-linux.nix` | gui = true, Linux |
      | `gui-darwin.nix` | gui = true, Darwin (always on macOS) |

      `minimal` gets only `core` + `env`: no shell comfort tools, no language
      toolchains, no tmux. It keeps `jq`/`wget`/`git-lfs`/`rsync`/`tree`/`ncdu`/`htop`
      in `core` itself: bootstrap/scripting/ops utilities, not comfort tools, so
      "minimal" means lean rather than feature-free.

      ## homeConfigurations (Linux / WSL2)

      Each profile is built for both `x86_64-linux` and `aarch64-linux`. The `aarch64` variant has a `-aarch64` suffix.

      | Profile | Modules | Use for |
      |---------|---------|---------|
      ${homeProfileRows}
      These are this repo's own configs, built with a placeholder identity to
      prove `flakeModules.default` works (see `parts/configs.nix`); they're not meant to be
      switched to directly. To get a config like one of these on a real
      machine: `nix flake init -t github:cdprice02/nix-atelier`, fill in your
      identity, then apply the config you named (see
      `templates/default/README.md`):
      ```sh
      nix run nixpkgs#nh -- home switch -c <name> -b bk .
      # After first apply, nh is on PATH:
      nh home switch -c <name> .
      ```

      ## darwinConfigurations (macOS)

      Darwin always includes GUI (`gui-darwin.nix`) and is always the `full` tier.

      | Profile | Use for |
      |---------|---------|
      ${darwinProfileRows}
      Apple Silicon only: Intel Macs are not supported from v5, and stay on
      v4.6.0.

      These are this repo's own configs (placeholder identity, not meant to
      be switched to directly, same as the home ones above). `darwin-rebuild`
      does not exist until after a real machine's first apply, so that one
      runs nix-darwin straight from the flake:
      ```sh
      sudo nix --extra-experimental-features "nix-command flakes" \
        run nix-darwin -- switch --flake .#<name>
      ```

      Every later apply goes through nh, `nh darwin switch -H <name> .`
      (or `just switch`, if working inside a clone of this repo itself
      rather than a consumer's own flake.nix).

      A consumer's own system-level settings (Homebrew casks, `system.defaults`,
      `networking.hostName`) go in `atelier.configs.darwin.<name>.systemModules`, nix-darwin
      modules merged after `system/darwin.nix`, so they extend lists and
      override framework defaults with normal module priorities. `modules`
      on a darwin entry reaches Home Manager only.

      Every GUI config installs Chrome and sets a default browser through one
      per-Config Home Manager option, `atelier.gui.defaultBrowser` (set it in
      the Config's `modules`, declared in `modules/gui.nix`). Darwin accepts `"duckduckgo"`
      (the default), `"chrome"`, `"firefox"` and `"safari"`; the system half reads
      the choice from the user's Home Manager config, installs its cask, and sets
      it during activation with `defaultbrowser`, which names DuckDuckGo `browser`
      (the option value stays `"duckduckgo"`); macOS shows a confirmation dialog
      only when the handler actually changes. Linux GUI, which has no DuckDuckGo
      build, accepts `"chrome"` (x86_64-linux only, the default there) and
      `"chromium"` (the default on aarch64-linux), and writes it to `xdg.mimeApps`.
      A value the OS cannot install fails evaluation.

      ## Customizing your machine

      The framework makes most decisions for you; a Config's `modules` cover
      the rest (see `templates/default/flake.nix` for the exact syntax):

      - `atelier.features.<name>.enable = true`: add a named feature (see
        `modules/features/`) on top of the tier, e.g. `minimal` plus just
        `tmux`. It is the only way to get an opt-in feature: `nix-index` adds
        comma (`, cowsay` runs a tool without installing it) and names the
        package behind an unknown command.
      - `atelier.features.<name>.enable = false`: drop a feature regardless
        of tier, e.g. `full` without `lang-rust`.
      - Your own Home Manager modules, from your flake or any path, for
        machine-specific settings (identity overrides, extra secrets,
        anything that shouldn't be public).

      Set shared values in `atelier.sharedModules`, applying to every Config,
      or in an individual `atelier.configs.<kind>.<name>.modules` entry,
      applying to that machine alone, so several machines can share one
      identity and still want different things.

      Regenerate this file and commit the result after any change that affects
      it (a new feature, a renamed tier); the `docs-drift` check fails
      otherwise, since this table is generated from the same data `flake.nix`
      builds `homeConfigurations` from:
      ```sh
      just docs
      ```
    '';

  # Collapse trailing blank lines down to exactly one final newline:
  # string-concatenating multi-line ''...'' blocks naturally accumulates
  # extra trailing newlines at each join point.
  dropTrailingEmpty =
    lines: if lines == [ ] || lib.last lines != "" then lines else dropTrailingEmpty (lib.init lines);
  normalizeTrailing =
    s: lib.concatStringsSep "\n" (dropTrailingEmpty (lib.splitString "\n" s)) + "\n";
in
{
  profilesMd = normalizeTrailing profilesMd;
}
