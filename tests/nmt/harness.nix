# The nmt test harness: every instance's Config is declared through
# flakeModules.default (mkFixture), with one extra module that scrubs its
# packages and switches off what would build a real derivation; the test
# modules are then layered on that Config with extendModules.
{
  nixpkgs,
  nmt,
  pkgsFor,
  mkFixture,
  installedPackageNames,
  userBase,
}:
let
  # ── Test harness (nmt) ───────────────────────────────────────────────────
  # nmt (home-manager's own module test framework) evaluates a home-manager
  # configuration with every derivation's outPath replaced by a
  # "@package-name@" placeholder, then runs bash assertions against the
  # rendered home-files tree. It never builds a real package, so it runs on
  # every system this flake targets.

  # Replaces a single derivation's outPath with "@name@" (its own name, not
  # the caller's attribute name, so e.g. buildPackages.gettext and
  # top-level gettext scrub identically). Reached only for the specific
  # top-level packages named below, never applied to the rest of pkgs.
  scrubDerivation =
    name: value:
    value
    // {
      outPath = "@${value.name or name}@";
      outputSpecified = true;
    };

  # Real, unscrubbed pkgs stay the default; only the specific packages this
  # repo actually installs (installedPackageNames, below, the same list
  # the docs/tool-catalog bidirectional check validates against) get
  # scrubbed. This is the inverse of scrubbing everything and clawing back
  # exceptions, and it is deliberate, not merely simpler: recursively
  # scrubbing the *whole* pkgs tree (the more obvious approach, tried
  # first) reaches into pkgs.stdenv's own internal bootstrap-stage
  # cross-references on darwin and breaks an internal consistency
  # assertion there (isBuiltByBootstrapFilesCompiler). home-manager's own
  # test suite hits the identical problem and solves it the same way
  # (tests/darwinScrublist.nix): start from real pkgs, scrub only a named
  # list of leaf application packages, never touch stdenv or anything not
  # explicitly named. Ported directly rather than rediscovered
  # independently; their own comment on it: "TODO: figure out stdenv
  # stubbing so we don't have to do this".
  #
  # A useful side effect: packages referenced only through option-value
  # string interpolation rather than home.packages (nix-direnv, this
  # repo's own kubernetes-helmPlugins.helm-diff) are never in
  # installedPackageNames, so they are never scrubbed and their
  # interpolated paths stay real absolute paths automatically; no
  # separate exception list needed for that class of failure at all.

  # Packages that must stay real regardless of installedPackageNames
  # membership, for two distinct reasons, both learned by actually trying to
  # build the smoke test rather than assumed up front; the failure mode
  # is identical either way: a real derivation ends up depending on the
  # fake "@name@" placeholder as one of its own build inputs, and the
  # builder can't run at all (not "package missing", literally "build
  # input @jq-1.7.1@ does not exist").
  #
  #  - fzf/zoxide/direnv: shell-tools.nix's mkInit genuinely *executes*
  #    these at build time (pkgs.runCommand "${cmd} > $out", capturing
  #    their static shell-init output), not merely referencing their path
  #    in rendered text.
  #  - Everything else here: also something this repo installs, but also
  #    something Home Manager's own internal derivations (fish config
  #    rendering, session-vars generation, gettext-based message
  #    formatting, mime-database updates in the profile's own activation)
  #    or nixpkgs' own darwin bootstrap (apple-sdk's build needs real jq)
  #    depend on as a genuine build input, independent of anything in this
  #    repo's own modules. Unlike programs.fish's generateCompletions or
  #    manual.manpages above, there is no "just disable it" option for
  #    either of these, so the fix is keeping the tool real rather than
  #    scrubbing something nixpkgs itself needs.
  #
  #    This is home-manager's own darwinScrublist.nix whitelist in full
  #    (its comment: "Needed by pretty much all tests"), taken wholesale
  #    rather than rediscovered one CI failure at a time; upstream
  #    already did the exhaustive enumeration once; the first two attempts
  #    at trimming it down here (assuming only a subset applied) each cost
  #    a full CI round-trip to find the next omission.
  mustStayReal = [
    "fzf"
    "zoxide"
    "direnv"
    "coreutils"
    "crudini"
    "jq"
    "desktop-file-utils"
    "diffutils"
    "findutils"
    "glibcLocales"
    "gettext"
    "gnugrep"
    "gnused"
    "shared-mime-info"
    "emptyDirectory"
    "babelfish"
    "fish"
    "lndir"
    "bash"
    # neovim.nix installs make for telescope-fzf-native, but it is also
    # every stdenv's own build tool: scrubbing it breaks stdenv itself.
    "gnumake"
  ];
  mkScrubbedPkgs =
    realPkgs:
    let
      overlay =
        _final: super:
        nixpkgs.lib.mapAttrs (
          name: value:
          if
            builtins.elem name installedPackageNames
            && !(builtins.elem name mustStayReal)
            && nixpkgs.lib.isDerivation value
          then
            scrubDerivation name value
          else
            value
        ) super;
    in
    (nixpkgs.lib.makeExtensible (_final: realPkgs)).extend (
      final: super: overlay final super // { buildPackages = super.buildPackages.extend overlay; }
    );

  # The module that makes a Config build-free: scrubbed pkgs and the switches
  # below. Added to a Config from flakeModules.default, which supplies the
  # rest of the profile.
  scrubModule =
    system:
    let
      scrubbedPkgs = mkScrubbedPkgs (pkgsFor system);
    in
    {
      # Option-type mismatches would fire against the "@name@" placeholders.
      _module.check = nixpkgs.lib.mkForce false;
      _module.args = {
        # mkForce: misc/nixpkgs.nix also sets _module.args.pkgs, from its own
        # reimport of pkgsPath at the same default priority as a bare
        # assignment here; an outright conflict, not merely a default to
        # override. mkForce breaks the tie in favor of the scrubbed pkgs,
        # which is the one point of this harness. pkgsPath itself is forced
        # to abort, matching home-manager's own test suite (tests/default.nix):
        # nothing in this repo's modules should ever need a real nixpkgs
        # reimport, and an abort here turns a silent real build into a loud
        # failure if that assumption ever breaks.
        pkgsPath = abort "pkgsPath is unavailable in the nmt harness: every package must come from the scrubbed pkgs";
        pkgs = nixpkgs.lib.mkForce scrubbedPkgs;
      };
      # programs.fish.generateCompletions builds one real runCommand
      # derivation per package in home.packages (reading each package's
      # /share/man to synthesize completions), regardless of whether the
      # package itself is scrubbed; unlike a string interpolation, this
      # is home-manager's own module code constructing new, genuinely
      # buildable derivations from the package list, which defeats the
      # entire premise of a scrub-based, build-free harness. Off here
      # only; the real profile still ships real completions.
      programs.fish.generateCompletions = false;
      # manual.manpages.enable (on by default) builds an options.json and
      # a full manpage from the whole option tree, using python3 as a
      # real build input; python3 is also something this repo installs
      # (lang-python.nix), so mkScrubbedPkgs scrubs it, and the manual
      # build then fails on a fake build input. Matches home-manager's
      # own test suite (tests/default.nix), whose comment is the reason
      # to disable this rather than add another scrub exception: "Avoid
      # including documentation since this will cause unnecessary
      # rebuilds of the tests."
      manual.manpages.enable = false;
    };

  # Tests live in ./tests/nmt, one file per area, folded together the same way
  # home-manager's own tests/default.nix folds its per-module test directories.
  #
  # Each distinct (tier, withGui, modules) combination needs its own Config,
  # since a test asserting on a GUI-only or feature-excluded rendered tree
  # cannot share the default full/headless one. `tests` is an already-imported
  # attrset (not a path): callers sometimes merge in a system-conditional
  # subset (darwin's keybindings.toml only applies on darwin systems), which is
  # simplest to decide with a plain Nix `lib.optionalAttrs` at the call site
  # rather than smuggling system-detection into the bash assertion scripts.
  #
  # nmt's own default.nix evaluates each test against a module list it is
  # handed, which a built Config does not expose; so this takes the part of it
  # that matters, one extendModules per test over nmt's own nmt.nix, and
  # returns the same `build` attrset (with its `all` aggregate).
  mkNmtTests =
    {
      system,
      tier ? "full",
      withGui ? false,
      modules ? [ ],
      tests,
    }:
    let
      config =
        (mkFixture {
          identity = userBase;
          configs.home.nmt = {
            inherit system;
            gui.enable = withGui;
            modules = [
              { atelier.tier = tier; }
              (scrubModule system)
            ]
            ++ modules;
          };
        }).homeConfigurations.nmt;

      evalTest =
        name: test:
        config.extendModules {
          modules = [
            (
              { config, ... }:
              {
                nmt.name = name;
                nmt.tested = config.home.activationPackage;
              }
            )
            "${nmt}/nmt.nix"
            test
          ];
        };

      # Each test's build is forced to a string so no evaluation stays live
      # while the aggregate is assembled, as nmt's own buildAllTests does.
      builds = nixpkgs.lib.mapAttrs (name: test: (evalTest name test).config.nmt.result.build) tests;
    in
    {
      build = builds // {
        all = (pkgsFor system).linkFarm "nmt-all-tests" (
          nixpkgs.lib.mapAttrsToList (name: path: {
            inherit name;
            path = "${path}";
          }) builds
        );
      };
    };
in
{
  inherit mkNmtTests;
}
