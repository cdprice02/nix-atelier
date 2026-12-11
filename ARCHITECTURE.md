# Architecture

How nix-atelier actually thinks: the quality bar, the compositor model, the
extension points, and the checks that fail loudly rather than silently
drifting. This is the single design document; the code and the generated
references ([options](docs/options.md), [tools](docs/tools.md),
[configs](docs/configs.md)) are the source of truth for everything else, so
option lists are not repeated here.

Terms such as Config, Host, Feature, Tier and System half are defined in
[GLOSSARY.md](GLOSSARY.md).

## Where things live

- `lib/`: flake plumbing only: the schema (`flake-module.nix`), config
  assembly (`builders.nix`), feature declarations (`features.nix`), the
  nixpkgs/Home Manager/nix-darwin pairing (`systems.nix`) and the wiring
  (`framework.nix`)
- `parts/`: flake-parts modules for this repo's own outputs: dogfooding
  configs, checks, the docs drift check, the formatter and the demo; the docs
  generators sit in `parts/docs/`
- `modules/`: Home Manager modules. Top level: the always-on modules and the
  GUI modules; `core/`: one job per file; `features/`: one feature per file;
  `lib/`: every helper a module uses, reached through the `atelierLib`
  module argument
- `system/`: the System halves a feature or the GUI contributes to nix-darwin
  and NixOS, plus the one owner of the Home Manager user lookup
- `pkgs/`: packages nixpkgs lacks
- `tests/`: one file per area; `tests/nmt/` holds the rendered-output checks
  ([CONTRIBUTING](CONTRIBUTING.md#adding-a-check))
- `templates/`: what `nix flake init -t` scaffolds for a consumer

File names under `lib/`, `modules/`, `parts/` and `tests/` are kebab-case.

## The quality bar

Every change is reviewed against four rules:

- **Deep modules.** A module hides a lot of behaviour behind a small
  interface: a feature is one file and one `enable` switch however much it
  wires. A shallow module, whose interface is as large as its body, is
  merged or removed.
- **One reason to change.** A module owns one job (`modules/core/` is one job
  per file), and one fact has one owner: `modules/features/tmux.nix` is the
  sole owner of `programs.tmux`.
- **Options are the only interface between modules.** A module reads another
  module's `config.atelier.*` values, never its internals or a shared
  helper's state. Helpers reach modules through the module arguments.
- **No dead options.** An option something reads and a consumer can
  meaningfully set; one with no reader is deleted, not documented. Every
  `atelier.*` option carries a description, since the options reference is
  rendered from it.

## The shape of a config

A config is a plain list of Home Manager modules, assembled in
`lib/builders.nix` from the system and `atelier.gui.enable`.

Every config starts from the same always-on base, regardless of `tier`:

- `atelier.nix` and `atelier-lib.nix`: the tier and GUI selectors every
  feature reads, and the `atelierLib` helper argument
- `core/*.nix`: shell init, SSH config and keys, git identity, the baseline
  package list, home identity, editor defaults, the end-of-activation failure
  report
- `doctor.nix`: the runtime health check, assembled from the checks other
  modules contribute
- `env.nix`: PATH and writable-prefix policy for Nix-managed runtimes
- `native-installers.nix`: the native-installer mechanism
- `dotfiles.nix`: `atelier.dotfiles`: config trees linked into HOME, the
  pinned flake input by default, a local clone for live editing
- `caret`: the shell prompt, always on, no opt-out (see "Decisions worth
  knowing" below)

On top of that, every file in `modules/features/` is one feature declaration
(`lib/features.nix`): its `atelier.features.<name>.enable` option, its own
options, its Home Manager config, its system halves and its unsupported
systems. `atelier.tier` only sets the enable defaults: `minimal` turns none
on, `full` every feature that is not opt-in. A Config's own
`atelier.features.<name>.enable` wins over the tier.

A Config's `gui.enable` adds `gui-linux.nix` or `gui-darwin.nix` based on
`system`, and defaults to on for darwin entries. A darwin Config with
`gui.enable = false` is a headless Mac, for example a build or CI host. Its
system half is gated in one place: `system/darwin-gui.nix` owns the default
browser, the desktop app casks and the copied app bundles, so a headless Mac
gets none of them. A feature never gates on the GUI itself; its darwin half
adds a desktop app to `atelier.gui.casks`, and the GUI module decides whether
it installs. Homebrew itself stays, because CLI formulae need it.

## The entry point: `flakeModules.default`

A consumer imports `flakeModules.default` and sets `atelier.identity` and
`atelier.configs.{home,darwin,nixos}.<name>`; the module produces
`homeConfigurations`, `darwinConfigurations` and `nixosConfigurations`.

`configs` splits by kind rather than one attrset with a `kind` field, so a
field that only makes sense for one kind (`hardwareModule` is nixos-only)
can't leak into another and silently do nothing. The module system has no
freeform type here, so a misspelled field is a real "option does not exist"
error, not a typo that quietly gets ignored.

Home and darwin configs are built by handing the Config's module list to
`home-manager.lib.homeManagerConfiguration` or `nix-darwin.lib.darwinSystem`
respectively; the nixos kind calls `nixpkgs.lib.nixosSystem` directly. None
of this repo's own dogfooding matrix (`parts/configs.nix` builds every
tier × GUI × architecture combination of its own placeholder identity) is
imposed on a real consumer; the flake module does no matrix generation.
You name exactly the configs you want.

## Extension points

### Adding a package to an existing feature

Add it to the relevant `modules/features/*.nix`, then run `just docs`: the
tool reference is generated from the package's own metadata.

### Adding a new feature

A feature is one file in `modules/features/` calling `mkFeature` (see
`lib/features.nix` for the fields). Nothing else needs updating: `full`
picks it up automatically, and `minimal` never includes it unless a consumer
enables it. A feature that doesn't build on some system declares
`unsupported = [ system ... ]`: tier defaults skip it there and enabling it
fails an assertion. `tests/features.nix` checks every declaration
from one table, so a new feature is covered without an edit.

### Adding a new config

This is entirely a consumer-side concern, not something you edit in
this repo. A real Host's config lives in that Host's own `flake.nix`,
importing `flakeModules.default` with whatever `atelier.configs.home.<name>` /
`darwin.<name>` / `nixos.<name>` entries it wants. See
`templates/default/flake.nix` (what `nix flake init -t` scaffolds) and
`lib/flake-module.nix`'s own option descriptions for every field each kind
accepts. This repo's own `parts/configs.nix` still builds a tier × GUI × arch
matrix of its own placeholder identity, but that's dogfooding the flake module
as its first real consumer, not a list you're expected to add your own
Host to.

## Drift guards

Checks fail evaluation outright (`throw`, not a warning) rather than
letting the codebase quietly drift out of sync with itself:

**Input pairing.** Home Manager and nix-darwin are each coupled to a
specific nixpkgs release. This repo carries one pair, rolling, for every
system. `checkReleasePair` (`lib/systems.nix`) compares release
strings and fails the whole flake on a mismatch, rather than the silent
warning Home Manager's own `enableNixpkgsReleaseCheck` gives by default,
which is easy to miss. Update both inputs of the pair together (`just update`
inside this repo takes no input argument, by design, so it can't update
only half the pair).

**Generated docs drift.** `docs/options.md`, `docs/configs.md` and
`docs/tools.md` are generated; the `docs-drift` check fails when a committed
copy is stale. A tool installed by a Config but reachable from no feature or
the always-on base fails generation, as does a `parts/docs/tool-why.nix` key naming a
package none of them installs.

**Unknown feature names.** `atelier.features.<name>` is an option set derived
from the declarations in `modules/features/`, so a typo is an "option does
not exist" error. Tiers themselves can't have this problem: they are derived
from the declarations, not hand-listed, so there's no second file that could
disagree with them.

**Schema validation.** The flake module's own options catch a misspelled
field anywhere in an `atelier.*` setting, the same way any NixOS or Home
Manager module option does; see "The entry point" above.

## The secrets story

Two kinds, deliberately not one:

- **Profile variables** known at build time (an AWS profile name, say) are
  plain `home.sessionVariables`. They are left unset by default: a hardcoded
  default risks a command silently hitting the wrong AWS account.
- **API keys and other real secrets** are never committed, not even
  encrypted, unless you opt in. The default path is a hand-maintained
  `~/.config/secrets/env` (gitignored, sourced by every shell; the format is
  in [docs/setup/secrets.md](docs/setup/secrets.md)). `atelier.features.secrets` is an opt-in upgrade
  to sops-nix, and its `enable` is the one switch for the whole mechanism:
  off, any `file` or `secrets` a Config sets are inert; on without a `file`,
  evaluation fails with an assertion. It is per Host rather than one
  shared file, since the same secret name can carry a different value on a
  work Host than on a personal one. Each secret is `file` (the default,
  not exported) or `export`; the option descriptions in
  [docs/options.md](docs/options.md) define both, and
  [docs/setup/secrets.md](docs/setup/secrets.md) walks through it.

## Decisions worth knowing

A few choices that are easy to trip over if you assume otherwise. Choices
that were hard to reverse and had real alternatives have an
[ADR](docs/adr/) instead.

- **`caret` is always the shell prompt, with no opt-out.** It isn't a
  feature you can exclude; it's part of the always-on base, the same tier
  as the core modules themselves.
- **The `full` tier runs a vendor `curl | bash` install script on first
  activation**, unconditionally, for Claude Code (`modules/features/claude.nix`)
  and for any `atelier.nativeInstallers` you declare yourself. See
  `SECURITY.md`'s scope section for what that means and how to see or
  change exactly what runs.
- **`modules/features/tmux.nix` is the sole permitted owner of
  `programs.tmux`.** Two modules setting one option can disagree silently
  (`historyLimit` is the example), so one module owns it.
- **A headless Mac keeps Homebrew and loses the desktop.** The Homebrew
  install, the CLI formulae and every CLI feature stay; casks, the default
  browser and copied apps go. See "The shape of a config" above.

## Where to go next

- [CONTRIBUTING.md](CONTRIBUTING.md): what kind of change belongs in a PR
  here versus in your own flake.nix, and how to validate one locally
- [docs/configs.md](docs/configs.md): the generated reference for every
  tier/GUI/architecture combination this repo builds of itself
- [docs/setup/](docs/setup/README.md): first-time setup, per platform
- [docs/adr/](docs/adr/): decisions that were hard to reverse, with the
  alternatives considered
- [CLAUDE.md](CLAUDE.md): what differs for an AI agent working in this repo
