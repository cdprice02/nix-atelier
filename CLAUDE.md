# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Is

A Nix framework, consumed rather than forked. `lib.mkConfigs` (`lib/mkConfigs.nix`) is the entry point: a consumer's own flake.nix pins this repo as a flake input and calls it with their identity and the configs they want. Nix is the only path; there are no fallback scripts. Supports macOS (nix-darwin, Apple Silicon), any Linux/WSL2 via standalone Home Manager, and NixOS (build-verified only: no real hardware in this loop, see `system/nixos.nix` and `tests/fixtures/nixos-hardware-stub.nix`).

This repo's own `flake.nix` is the first real caller of `lib.mkConfigs`, using a placeholder identity (not meant to be switched to on a real machine) to prove the entry point works standalone rather than as a special-cased internal path.

Claude Code and Neovim configs are submodules under `config/`, provisioned automatically by Home Manager on first activation for a machine that has this repo checked out locally, at `atelier.checkoutPath` (default `~/.nix-atelier`). A pure flake-input-only consumer with no local checkout should drop `claude`/`neovim`/`git-tools` via `features.exclude` instead. `config/skills` is a further submodule, not symlinked anywhere: `just link-skills` promotes its skills into `config/claude/skills/` as plain unnamespaced user skills.

## Repo Layout

```text
  flake.nix                    # Entry point: inputs, this repo's own placeholder-identity configs, lib.mkConfigs export
  flake.lock
  justfile                     # Task runner, the sole interface (`just --list`)
  .sops.yaml                   # Placeholder-recipient example; real one lives in your private repo
  secrets/secrets.yaml.example # Placeholder-only; real secrets.yaml lives in your private repo
  secrets.env.example          # Template for the manual ~/.config/secrets/env
  treefmt.nix                  # nix fmt / CI formatting config: nixfmt, statix, deadnix, mdformat
  lib/
    mkConfigs.nix               # The consumable entry point: typed schema (lib.evalModules), per-kind builders
    systems.nix                 # The resolved pkgs/home-manager/nix-darwin
  templates/
    default/                    # `nix flake init -t github:cdprice02/nix-atelier` scaffold: consumer flake.nix, a machine module, sops examples
  modules/
    core/                       # always on, one job per file: shell.nix (shells, caret, vim), ssh.nix (config, key, host key, submodule overrides), git.nix (identity, ignores, delta), packages.nix (baseline tools), home.nix (username, homeDirectory, stateVersion)
    env.nix                    # Always on: PATH / writable-prefix policy for Nix-managed runtimes
    machine.nix                 # Always on: atelier.* options (aws, nativeInstallers, configRepos, sops, submodules, obsidianVault)
    features.nix                # Feature name -> module path registry; `full` tier is every key in it
    tool-catalog.nix           # Package -> description, for the generated docs/tools.md
    docs-gen.nix                # Generates docs/profiles.md + docs/tools.md
    secrets-sops.nix            # Always imported, inert unless atelier.sops.file is set
    lib/
      hm-compat.nix              # Option-name helpers for renamed home-manager options
      native-installer.nix       # Shared curl-piped-installer runner, used by claude.nix and machine.nix
    features/
      shell-tools.nix          # fonts, zoxide/fzf/direnv, ripgrep/bat/eza/hyperfine/etc.
      lang-rust.nix             # rustup toolchains + cargo tools
      lang-node.nix              # node, fnm, bun
      lang-python.nix            # python3, uv, jupyterlab
      cloud.nix                 # AWS tooling; reads atelier.aws.profile
      claude.nix                 # claude-code (native installer), .claude symlink
      neovim.nix                  # nvim + treesitter build deps, ~/.config/nvim symlink, EDITOR=nvim
      k8s.nix                    # kubectl, helm, helmfile
      tmux.nix                    # sole owner of tmux config, historyLimit=50000, tmux-sessionizer
      git-tools.nix               # gh, glab, difftastic, git-filter-repo, pre-commit
      nix-tools.nix               # nixd, nixfmt
      data.nix                    # duckdb
      qmk.nix                     # qmk
      bitwarden.nix               # bw CLI (prebuilt binary on darwin, pkgs/); the Linux desktop app is bitwarden-gui-linux.nix (GUI only), the darwin cask is system/features/bitwarden-darwin.nix
      tailscale.nix               # no-op on Home Manager; real install is the system half in system/features/
    gui.nix                     # Shared GUI module (packages, alacritty, vscode, difftool) and the atelier.gui.defaultBrowser option
    gui-linux.nix               # Linux GUI: obsidian, alacritty, vscode
    gui-darwin.nix               # macOS GUI: obsidian, alacritty, vscode, osxkeychain
  pkgs/                        # Derivations nixpkgs lacks or that need a pin: bitwarden-cli-darwin.nix
  system/
    darwin.nix                 # macOS system settings + Homebrew
    nixos.nix                  # NixOS system settings; referenced by lib/mkConfigs.nix's nixos kind
  config/
    git/
      gitalias/                # git submodule (fork of GitAlias/gitalias)
    claude/                    # git submodule, symlinked to ~/.claude by Home Manager
    nvim/                      # git submodule (cdprice02/nvim-config), symlinked to ~/.config/nvim
    skills/                    # git submodule (fork of mattpocock/skills); `just link-skills` symlinks promoted skills into config/claude/skills/
  docs/                        # profiles.md and tools.md are GENERATED; edit docs-gen.nix
    bootstrap.md               # First-time setup per target
    profiles.md                # Profile reference (generated)
    tools.md                   # Tool reference (generated)
    troubleshooting.md         # Common first-boot failures
  tests/
    fixtures/                  # nixos-hardware-stub.nix: synthetic hardware-configuration.nix for build-verify only
    default.nix                # The explicit list of check files; mk-eval-check.nix is the helper
    schema.nix features.nix gui.nix secrets.nix env.nix doctor.nix template.nix native-installers.nix  # eval checks, one file per area
    nmt/                       # nmt module tests; nmt-instances.nix wires each harness variant into `checks`
  .github/actions/
    setup-nix/                 # Composite action: Nix install + per-job store cache (callers check out first)
  .github/workflows/
    check.yml                  # get-profiles, flake-check matrix (incl. formatting), eval-all, build matrices, ci-ok (the only required check)
    bootstrap-smoke-test.yml   # Documented bootstrap (template scaffold), from scratch, in a container
    security.yml               # gitleaks
    update-flake-lock.yml      # Weekly atomic `just update` PR
```

## Key Commands

Prefer `just`: it is the sole interface and handles OS/arch dispatch. These are for working inside a clone of this repo itself; a real consumer's own flake.nix (see "Consuming this framework" below) calls `nh home switch`/`nh darwin switch` directly, no justfile.

| Task                                           | Command                                                             |
| ---------------------------------------------- | ------------------------------------------------------------------- |
| Apply config (any OS)                          | `just switch [profile]`                                             |
| Apply config (Mac, explicit)                   | `nh darwin switch -H <config> ~/.nix-atelier`                       |
| Apply config (Linux/WSL, explicit)             | `nh home switch -c <profile> -b bk ~/.nix-atelier`                  |
| First apply on a Mac (no `darwin-rebuild` yet) | `sudo nix run nix-darwin -- switch --flake ~/.nix-atelier#<config>` |
| Update flake inputs                            | `just update`                                                       |
| Validate                                       | `just check` (`nix flake check`, includes formatting/lints)         |
| List known CVEs in what this machine runs      | `just audit` (vulnix, runtime closure; manual, not a CI gate)       |
| Regenerate docs                                | `just docs`                                                         |

No `--impure` anywhere: this repo's own flake.nix uses a placeholder identity (a literal, not read from any external file), so `nix flake check`/every apply above is fully pure. `-b bk` is required on a Linux first apply, or Home Manager refuses to overwrite the distro's `~/.bashrc`/`~/.profile`.

`just switch` applies via `nh` (`nh darwin switch`/`nh home switch`), which
prints a package/closure diff before activating and self-elevates internally
when root is needed (no leading `sudo`). Non-interactive by default; trailing
args pass through to nh, e.g. `just switch full -n` for a dry-run diff with
no activation, or `just switch full -a` to pause for confirmation. The
"explicit" rows above call the underlying tools directly, bypassing nh.

## Consuming this framework

A real machine's config lives in its own flake.nix, not in this repo:

```nix
{
  inputs.nix-atelier.url = "github:cdprice02/nix-atelier";
  outputs = { nix-atelier, ... }:
    nix-atelier.lib.mkConfigs {
      identity = { username; name; email; github.user; };
      configs.home.full = { tier = "full"; system = "x86_64-linux"; };
      # configs.darwin.<name> / configs.nixos.<name> also available.
    };
}
```

`nix flake init -t github:cdprice02/nix-atelier` scaffolds exactly this (`templates/default/flake.nix`). `lib/mkConfigs.nix`'s schema (`lib.evalModules`, so a misspelled field is a real error, not a silent no-op) documents every field `configs.home`/`.darwin`/`.nixos` accepts. Machine-level integration that isn't part of the schema (AWS profile, native installers, private config repo clones, sops secrets, submodule remote overrides) is set per-config via `extraConfig`, targeting the `atelier.*` options `modules/machine.nix` declares -- see that file and `modules/secrets-sops.nix`.

## Architecture

### `flake.nix`

Declares `nixpkgs`, `nix-darwin`, `home-manager`, `caret`, `sops-nix`, `mac-app-util`, `nix-homebrew`, `treefmt-nix`, `nmt` inputs.

#### Input pairing invariant

Home Manager's modules (and nix-darwin) are coupled to their nixpkgs release,
so every home-manager / nix-darwin input must be release-matched to its
nixpkgs input. One pair serves every system:

| Target                      | nixpkgs   | home-manager   | nix-darwin   | Tracks                                   |
| --------------------------- | --------- | -------------- | ------------ | ---------------------------------------- |
| Linux/WSL2 + aarch64-darwin | `nixpkgs` | `home-manager` | `nix-darwin` | rolling (`nixpkgs-unstable` + HM master) |

`checkReleasePair` in `lib/systems.nix` fails evaluation on a mismatch (HM's
own `enableNixpkgsReleaseCheck` only warns, which is easy to miss). Always
update both inputs together via `just update`, which takes no input argument
by design; never `nix flake update <single-input>`.

Intel Macs are not supported from v5; see
[ADR 0003](docs/adr/0003-intel-macs-are-dropped.md).

Outputs:

- `lib.mkConfigs`: the consumable entry point (see "Consuming this framework" above)
- `homeConfigurations`/`darwinConfigurations`/`nixosConfigurations`: this repo's own placeholder-identity configs, built through `lib.mkConfigs` the same way any consumer's would be. Not meant to be switched to on a real machine.

### `lib/mkConfigs.nix`

`{ identity; configs; features; }` -> `{ homeConfigurations; darwinConfigurations; nixosConfigurations; }`. `configs` splits by kind (`configs.home`/`.darwin`/`.nixos`) rather than one attrset with a `kind` field, so a field belonging to one kind can't leak into another. Home and darwin kinds reuse `mkProfile` (below) unchanged; the nixos kind uses `nixpkgs.lib.nixosSystem` directly, no new flake input. Deliberately does no matrix generation (tier x gui x arch and similar): that's this repo's own convenience for dogfooding every combination, done in `flake.nix` before calling `mkConfigs`, not something the function imposes on every consumer.

### Profile compositor

`mkProfile { tier, withGui, system, userData, featuresOverride }` produces the module list for a profile:

- `tier`: `minimal` | `full`, both derived from `modules/features.nix` (`minimal = []`, `full = builtins.attrNames features`), so a new feature joins `full` automatically with no list to maintain
- `withGui`: bool, auto-selects `gui-linux.nix` or `gui-darwin.nix`

Every profile starts with `core/*.nix` + `env.nix` + `machine.nix` + `secrets-sops.nix` + caret (all always-on), then the tier's features (`userData.extraFeatures`/`features.extra` in a mkConfigs call, added) and `excludeFeatures`/`features.exclude` (subtracted), then any `extraModulePaths`/`features.extraModulePaths` entries (private, machine-specific modules outside this repo, imported by absolute path), then GUI. `homeConfigurations`/`darwinConfigurations` names for this repo's own configs are generated from tier × gui × arch in `flake.nix`, not hand-listed.

### Secrets

Two tiers:

- **Profile vars** (known at build time): set via `home.sessionVariables` in Nix. `AWS_PROFILE` is opt-in this way, via `atelier.aws.profile` (unset by default: a hardcoded default risks hitting the wrong account).
- **API keys**: stored in `~/.config/secrets/env` (gitignored, never committed). Shell init sources this file on every session. See `secrets.env.example` at the repo root for the manual-copy template. Optionally populated via sops-nix instead: set `atelier.sops.secrets` (name to `{ mode = "file" | "export"; }`, default `file`; the option's description defines both modes) and `atelier.sops.file` (an absolute path to your own, private secrets.yaml, never this repo's own `secrets/secrets.yaml.example`, which is encrypted for a placeholder recipient nobody holds). `atelier.sops.file`'s presence is the on/off switch, no separate flag. Both are per-machine, so a token that genuinely differs by machine gets its own file per machine rather than one shared file. See `modules/secrets-sops.nix`, `modules/machine.nix`, and `docs/bootstrap.md`.

### Submodule overrides

`atelier.submodules` (set via a config's `extraConfig`) accepts an optional attrset. For each key matching a submodule name, Home Manager activation adds a `private` remote and checks out a tracking branch automatically; no manual git setup needed after a switch. Leave the block empty to use the default public submodule remotes.

### VS Code

Binary managed by Nix. Extensions and settings via GitHub Settings Sync; nothing declared in Nix.

### SSH

`programs.ssh` in `modules/core/ssh.nix` generates `~/.ssh/config`. Key name derived from email prefix (part of `identity`). Key generated on first activation if missing.

`modules/core/ssh.nix` also sets `includes = ["~/.ssh/config.d/*"]` unconditionally, so machine-specific SSH stubs (a work VPN jump host, a private GitLab instance) are unmanaged files dropped there by hand or by an `extraModulePaths` module, never a tracked file in this repo.

### CA bundle env vars (Linux/WSL2 only)

`env.nix` points Nix-managed tools (curl, AWS CLI, `requests`, npm) at the system CA bundle via `SSL_CERT_FILE`/`NODE_EXTRA_CA_CERTS`/`REQUESTS_CA_BUNDLE`, since they don't inherit the system trust store the way distro-packaged binaries do. `atelier.env.caBundle` overrides the path (default: the Debian location, none on darwin). Not corporate-specific: it just points at whatever `/etc/ssl/certs/ca-certificates.crt` already contains, including a corporate root CA if one's been installed there system-wide.
