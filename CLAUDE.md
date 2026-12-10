# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Is

A Nix framework, consumed rather than forked. `flakeModules.default` (`lib/flake-module.nix`) is the only entry point: a consumer's own flake.nix pins this repo as a flake input, imports it and sets their identity and the configs they want. Nix is the only path; there are no fallback scripts. Supports macOS (nix-darwin, Apple Silicon), any Linux/WSL2 via standalone Home Manager, and NixOS (build-verified only: no real hardware in this loop, see `system/nixos.nix` and `tests/fixtures/nixos-hardware-stub.nix`).

This repo's own `flake.nix` is the first real consumer of `flakeModules.default`, using a placeholder identity (not meant to be switched to on a real machine) to prove the entry point works standalone rather than as a special-cased internal path.

Claude Code, Neovim and gitalias configs are pinned non-flake inputs, linked read-only from the Nix store through `atelier.dotfiles.<name>` (`modules/dotfiles.nix`): a fresh Config needs no clone and no key. Set an entry's `source` to a local clone to edit it live; a fork swaps an input with `follows`.

## Repo Layout

```text
  flake.nix                    # Inputs, then flake-parts mkFlake over parts/*.nix
  parts/                       # configs.nix (flakeModules.default, template, this repo's own Configs), checks.nix, docs.nix, formatter.nix
  flake.lock
  justfile                     # Task runner, the sole interface (`just --list`)
  .sops.yaml                   # Placeholder-recipient example; real one lives in your private repo
  secrets/secrets.yaml.example # Placeholder-only; real secrets.yaml lives in your private repo
  secrets.env.example          # Template for the manual ~/.config/secrets/env
  treefmt.nix                  # nix fmt / CI formatting config: nixfmt, statix, deadnix, mdformat
  lib/
    builders.nix                # Per-kind builders (home, darwin, nixos) and the profile module list
    flake-module.nix            # flakeModules.default: atelier.identity, atelier.configs.{home,darwin,nixos}.<name>, shared module lists
    framework.nix               # Bindings shared by the parts and the flake module, built from the inputs
    systems.nix                 # The resolved pkgs/home-manager/nix-darwin
  templates/
    default/                    # `nix flake init -t github:cdprice02/nix-atelier` scaffold: consumer flake.nix, a machine module, sops examples
  modules/
    core/                       # always on, one job per file: shell.nix (shells, caret, vim), ssh.nix (config, key, host key), git.nix (identity, ignores, delta), packages.nix (baseline tools), home.nix (username, homeDirectory; stateVersion is the Config's own, a clear throw when unset)
    env.nix                    # Always on: PATH / writable-prefix policy for Nix-managed runtimes
    dotfiles.nix                # atelier.dotfiles: config trees linked into HOME, pinned input by default, a local path for live editing
    machine.nix                 # Always on: atelier.* machine facts (nativeInstallers)
    atelier.nix                 # atelier.tier and atelier.gui.enable: the selectors features read
    docs-gen.nix                # Generates docs/profiles.md
    lib/
      native-installer.nix       # Shared curl-piped-installer runner, used by claude.nix and machine.nix
    features/
      shell-tools.nix          # fonts, zoxide/fzf/direnv, ripgrep/bat/eza/hyperfine/etc.
      lang-rust.nix             # rustup toolchains + cargo tools
      lang-node.nix              # node, fnm, bun
      lang-python.nix            # python3, uv, jupyterlab
      cloud.nix                 # AWS tooling; reads atelier.features.cloud.aws.profile
      claude.nix                 # claude-code (native installer), .claude symlink
      neovim.nix                  # nvim + treesitter build deps, ~/.config/nvim symlink, EDITOR=nvim
      k8s.nix                    # kubectl, helm, helmfile
      tmux.nix                    # sole owner of tmux config, historyLimit=50000, tmux-sessionizer
      git-tools.nix               # gh, glab, difftastic, git-filter-repo, pre-commit
      nix-tools.nix               # nixd, nixfmt
      data.nix                    # duckdb
      qmk.nix                     # qmk
      bitwarden.nix               # bw CLI (prebuilt binary on darwin, pkgs/); the Linux desktop app with a GUI, the darwin cask as its system half
      tailscale.nix               # no-op on Home Manager; the real install is its darwin and nixos system halves
    gui.nix                     # Shared GUI module (packages, alacritty, vscode, difftool) and the atelier.gui.defaultBrowser option
    gui-linux.nix               # Linux GUI: obsidian, alacritty, vscode
    gui-darwin.nix               # macOS GUI: obsidian, alacritty, vscode, osxkeychain
  pkgs/                        # Derivations nixpkgs lacks or that need a pin: bitwarden-cli-darwin.nix
  system/
    darwin.nix                 # macOS system settings + Homebrew
    nixos.nix                  # NixOS system settings; referenced by lib/builders.nix's nixos builder
  docs/                        # profiles.md, options.md and tools.md are GENERATED; edit their generators
    setup/                     # First-time setup per platform
    profiles.md                # Profile reference (generated)
    options.md                 # Option reference (generated)
    tools.md                   # Tool reference (generated)
    troubleshooting.md         # Common first-boot failures
  tests/
    fixtures/                  # nixos-hardware-stub.nix: synthetic hardware-configuration.nix for build-verify only
    default.nix                # The explicit list of check files; mk-eval-check.nix is the helper
    schema.nix feature-contract.nix gui.nix secrets.nix env.nix doctor.nix template.nix native-installers.nix  # eval checks, one file per area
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
  inputs.flake-parts.follows = "nix-atelier/flake-parts";
  outputs = inputs@{ flake-parts, nix-atelier, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ nix-atelier.flakeModules.default ];
      systems = [ "x86_64-linux" ];
      atelier = {
        identity = { username = "..."; name = "..."; email = "..."; github.user = "..."; };
        configs.home.full = { system = "x86_64-linux"; modules = [ { home.stateVersion = "26.11"; } ]; };
        # configs.darwin.<name> / configs.nixos.<name> also available.
      };
    };
}
```

`nix flake init -t github:cdprice02/nix-atelier` scaffolds exactly this (`templates/default/flake.nix`). `lib/flake-module.nix`'s option declarations (a misspelled field is a real error, not a silent no-op) document every field `atelier.configs.home`/`.darwin`/`.nixos` accepts. Everything else is set in a Config's `modules`: native installers via the `atelier.*` options `modules/machine.nix` declares, and feature options (AWS profile, sops secrets) via `atelier.features.<name>.*`.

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

- `flakeModules.default`: the consumable entry point (see "Consuming this framework" above)
- `homeConfigurations`/`darwinConfigurations`/`nixosConfigurations`: this repo's own placeholder-identity configs, built through `flakeModules.default` the same way any consumer's would be. Not meant to be switched to on a real machine.

### `lib/flake-module.nix` and `lib/builders.nix`

`flake-module.nix` declares `atelier.identity`, `atelier.configs.{home,darwin,nixos}.<name>` and the shared module lists, and maps each entry through `builders.nix` into `homeConfigurations`/`darwinConfigurations`/`nixosConfigurations`. `configs` splits by kind rather than one attrset with a `kind` field, so a field belonging to one kind can't leak into another. Home and darwin kinds share one profile module list; the nixos kind uses `nixpkgs.lib.nixosSystem` directly, no new flake input. No matrix generation (tier x gui x arch and similar): that's this repo's own convenience for dogfooding every combination, done in `parts/configs.nix`.

### Profile module list

`profileModules` in `lib/builders.nix` produces the module list for a Config from its system and `atelier.gui.enable`. `atelier.tier` (`minimal` | `full`, derived from the declarations in `modules/features/`: `minimal` none, `full` every feature that is not opt-in) only sets each `atelier.features.<name>.enable` default, so a new feature joins `full` automatically with no list to maintain.

Every profile starts with `core/*.nix` + `env.nix` + `machine.nix` + caret (all always-on), then every feature declaration (each gated by its own enable), then GUI (`gui-linux.nix` or `gui-darwin.nix`, chosen by system). A Config's own `modules` follow. `homeConfigurations`/`darwinConfigurations` names for this repo's own configs are generated from tier × gui × arch in `parts/configs.nix`, not hand-listed.

### Secrets

Two tiers:

- **Profile vars** (known at build time): set via `home.sessionVariables` in Nix. `AWS_PROFILE` is opt-in this way, via `atelier.features.cloud.aws.profile` (unset by default: a hardcoded default risks hitting the wrong account).
- **API keys**: stored in `~/.config/secrets/env` (gitignored, never committed). Shell init sources this file on every session. See `secrets.env.example` at the repo root for the manual-copy template. Optionally populated via sops-nix instead: set `atelier.features.secrets.secrets` (name to `{ mode = "file" | "export"; }`, default `file`; the option's description defines both modes) and `atelier.features.secrets.file` (an absolute path to your own, private secrets.yaml, never this repo's own `secrets/secrets.yaml.example`, which is encrypted for a placeholder recipient nobody holds). The feature stays inert until `file` is set. Both are per-machine, so a token that genuinely differs by machine gets its own file per machine rather than one shared file. See `modules/features/secrets.nix`, `modules/machine.nix`, and `docs/setup/secrets.md`.

### VS Code

Binary managed by Nix. Extensions and settings via GitHub Settings Sync; nothing declared in Nix.

### SSH

`programs.ssh` in `modules/core/ssh.nix` generates `~/.ssh/config`. Key name derived from email prefix (part of `identity`). Key generated on first activation if missing.

`modules/core/ssh.nix` also sets `includes = ["~/.ssh/config.d/*"]` unconditionally, so machine-specific SSH stubs (a work VPN jump host, a private GitLab instance) are unmanaged files dropped there by hand or by a Config's own module, never a tracked file in this repo.

### CA bundle env vars (Linux/WSL2 only)

`env.nix` points Nix-managed tools (curl, AWS CLI, `requests`, npm) at the system CA bundle via `SSL_CERT_FILE`/`NODE_EXTRA_CA_CERTS`/`REQUESTS_CA_BUNDLE`, since they don't inherit the system trust store the way distro-packaged binaries do. `atelier.env.caBundle` overrides the path (default: the Debian location, none on darwin). Not corporate-specific: it just points at whatever `/etc/ssl/certs/ca-certificates.crt` already contains, including a corporate root CA if one's been installed there system-wide.
