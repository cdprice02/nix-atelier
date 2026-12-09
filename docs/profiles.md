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
Claude Code, and everything else in `modules/features.nix`.

**Desktop Linux?** Add `-gui`: adds Obsidian, Alacritty, and VS Code.

**macOS?** Use `full-darwin` (Apple Silicon): GUI is always included on
Darwin, and there is no `minimal` Mac config.

---

Profiles are composed from three axes by `mkProfile` in `flake.nix`. You
never manually list modules.

```text
tier    : minimal | full
withGui : false | true  (auto-selects gui-linux or gui-darwin)
system  : x86_64-linux | aarch64-linux | aarch64-darwin
```

`tier` expands into a set of named features: `minimal` is `[]`, `full` is
every key in `modules/features.nix` except the opt-in ones, so a new
feature joins `full` automatically with no list to maintain. A
`lib.mkConfigs` caller can add
features beyond a config's tier via `features.extra`, or drop specific
ones via `features.exclude`: see `templates/default/flake.nix`.

## Module composition

Hand-maintained, not generated (below the per-profile tables).

| Module | Included when |
|--------|--------------|
| `base.nix` ("core") | always |
| `env.nix` | always |
| every `features/*.nix` | tier = full (unless opt-in), or named in `features.extra`, minus anything in `features.exclude` |
| `features.extraModulePaths` entries | always, if set in a mkConfigs call (private, machine-specific modules) |
| `gui.nix` | Shared GUI settings and the `atelier.gui.defaultBrowser` option; imported by both files below |
| `gui-linux.nix` | withGui = true, Linux |
| `gui-darwin.nix` | withGui = true, Darwin (always on macOS) |

`minimal` gets only `core` + `env`: no shell comfort tools, no language
toolchains, no tmux. It keeps `jq`/`wget`/`git-lfs`/`rsync`/`tree`/`ncdu`/`htop`
in `core` itself: bootstrap/scripting/ops utilities, not comfort tools, so
"minimal" means lean rather than feature-free.

## homeConfigurations (Linux / WSL2)

Each profile is built for both `x86_64-linux` and `aarch64-linux`. The `aarch64` variant has a `-aarch64` suffix.

| Profile | Modules | Use for |
|---------|---------|---------|
| `minimal` | core only | Bootstrap or low-resource machine |
| `minimal-aarch64` | core only | Bootstrap or low-resource machine |
| `minimal-gui` | core only + gui-linux | Minimal desktop Linux |
| `minimal-gui-aarch64` | core only + gui-linux | Minimal desktop Linux |
| `full` | core + every feature | Full dev environment: Linux / WSL2 |
| `full-aarch64` | core + every feature | Full dev environment: Linux / WSL2 |
| `full-gui` | core + every feature + gui-linux | Full desktop Linux |
| `full-gui-aarch64` | core + every feature + gui-linux | Full desktop Linux |

These are this repo's own configs, built with a placeholder identity to
prove `lib.mkConfigs` works (see `flake.nix`); they're not meant to be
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
| `full-darwin` | macOS (Apple Silicon) |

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
`networking.hostName`) go in `configs.darwin.<name>.systemConfig`, an
inline nix-darwin module merged after `system/darwin.nix`, so it extends
lists and overrides framework defaults with normal module priorities.
`extraConfig` on a darwin entry reaches Home Manager only.

Every GUI config installs Chrome and sets a default browser through one
per-Config Home Manager option, `atelier.gui.defaultBrowser` (set it in
`extraConfig`, declared in `modules/gui.nix`). Darwin accepts `"duckduckgo"`
(the default), `"chrome"`, `"firefox"` and `"safari"`; the system half reads
the choice from the user's Home Manager config, installs its cask, and sets
it during activation with `defaultbrowser`, which names DuckDuckGo `browser`
(the option value stays `"duckduckgo"`); macOS shows a confirmation dialog
only when the handler actually changes. Linux GUI, which has no DuckDuckGo
build, accepts `"chrome"` (x86_64-linux only, the default there) and
`"chromium"` (the default on aarch64-linux), and writes it to `xdg.mimeApps`.
A value the OS cannot install fails evaluation.

## Customizing your machine

The framework makes most decisions for you; three escape hatches in a
`lib.mkConfigs` call's `features` argument cover the rest (see
`templates/default/flake.nix` for the exact syntax):

- `features.extra`: add named features (see `modules/features.nix`) on
  top of a config's tier, e.g. `minimal` plus just `tmux`. It is the
  only way to get an opt-in feature: `nix-index` adds comma
  (`, cowsay` runs a tool without installing it) and names the
  package behind an unknown command.
- `features.exclude`: drop features regardless of tier, e.g. `full`
  without `lang-rust`.
- `features.extraModulePaths`: absolute paths to private,
  machine-specific home-manager modules that live outside this repo
  entirely (identity overrides, extra secrets, anything that shouldn't
  be public).

Each can be set at the top of a `lib.mkConfigs` call, applying to every
config it produces, or on an individual `configs.<kind>.<name>` entry,
applying to that machine alone. A per-config block adds to the
call-level one rather than replacing it, so several machines can share
one identity and still want different things.

Regenerate this file and commit the result after any change that affects
it (a new feature, a renamed tier); the `docs-drift` check fails
otherwise, since this table is generated from the same data `flake.nix`
builds `homeConfigurations` from:
```sh
just docs
```
