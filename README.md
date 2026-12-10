# nix-atelier

[![CI](https://github.com/cdprice02/nix-atelier/actions/workflows/check.yml/badge.svg)](https://github.com/cdprice02/nix-atelier/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A Nix framework for reproducible dev environments, built on [Home Manager](https://github.com/nix-community/home-manager) and [nix-darwin](https://github.com/nix-darwin/nix-darwin): macOS (Apple Silicon), any Linux/WSL2, and NixOS (build-verified), same modules, one command. Consumed, not forked: pin it as a flake input, import `flakeModules.default` with your identity, get a full dev environment on any Host.

Host-specific and private data (work identity, real secrets, anything that shouldn't be public) never has to live in this repo: it lives in your own flake.nix instead. See [docs/options.md](docs/options.md) for every option, [templates/default/](templates/default/) for the private-data pattern, and [CONTRIBUTING.md](CONTRIBUTING.md) for how to adapt the framework itself.

## Why this, not something else

- **vs. [nix-starter-configs](https://github.com/Misterio77/nix-starter-configs) or plain dotfiles**: those are templates you copy and make your own; there's no ongoing relationship to the upstream repo once you fork. nix-atelier is a flake input you pin and bump, so framework fixes and new features arrive the way a library dependency update does, not by re-merging a divergent fork.
- **vs. [snowfall-lib](https://github.com/snowfallorg/lib) or [ez-configs](https://github.com/ehllie/ez-configs)**: both are directory-convention-driven layers on top of [flake-parts](https://flake.parts/), generating your `nixosConfigurations`/`homeConfigurations` from where files sit in your tree. nix-atelier is a flake-parts module, but you name each Config explicitly rather than generating them from where files sit, and it also ships an opinionated, curated feature set (a specific shell/git/language toolchain, already selected and catalogued) rather than being a generic scaffold with no opinion on what you install.
- **vs. hand-rolled dotfiles with no Nix at all**: no reproducibility across Hosts, no pinned dependency versions, and every "works on my machine" fix has to be re-applied by hand everywhere else.

## Quick start

Follow the setup page for your platform, top to bottom: [docs/setup/](docs/setup/README.md) covers macOS, Linux with and without root, WSL2 and NixOS. The consumer flake you switch to starts from the template:

```sh
nix flake init -t github:cdprice02/nix-atelier
```

See [templates/default/README.md](templates/default/README.md) for what the scaffolded `flake.nix` looks like and where to find every field it accepts. After the first switch, your consumer flake's `just switch <name>` applies a Config, printing the package and closure-size diff before activating (add `-n` to stop after the diff).

Every switch goes through [nh](https://github.com/nix-community/nh), which shows what changes before anything activates. Here a Host on the `minimal` tier previews moving to `full`:

![nh home switch -n -c full: version changes, the added packages, and the closure-size change, printed before activating](docs/assets/nh-switch.gif)

## Tiers and features

A Config sets `atelier.tier` to `minimal` (core only) or `full` (every
feature that is not opt-in), then turns single features on or off with
`atelier.features.<name>.enable`. [docs/options.md](docs/options.md) lists
every `atelier.*` option, [docs/tools.md](docs/tools.md) the tools the
framework installs (the [glossary](GLOSSARY.md) defines Config, Host, Feature
and Tier), and [docs/configs.md](docs/configs.md) every Config and the features each Tier turns on.
macOS configs are Apple Silicon only.

## FAQ

**Do I need to already know Nix?**
Some comfort with the language helps for extending the framework (adding a feature, writing a Config's own module), but consuming it as-is just means filling in a ~15-line `flake.nix` and running one command. See the Quick start above and [docs/setup/](docs/setup/README.md).

**Does it work on an Intel Mac?**
No, not from v5. Stay on the v4.6.0 tag, the last release that supports it (on nixpkgs 25.05, with no nixpkgs security fixes). See [ADR 0003](docs/adr/0003-intel-macs-are-dropped.md).

**Is NixOS supported?**
Yes, as a third config kind alongside Home Manager and nix-darwin, but build-verified only: there's no real NixOS hardware in this project's own CI loop, so a NixOS config is proven to evaluate and build, not to boot.

**What if I need a tool that isn't in the default feature set?**
Set `atelier.features.<name>.enable` in a Config's `modules` to add or drop a feature, and add your own Home Manager modules to the same list. See [docs/options.md](docs/options.md) and [templates/default/](templates/default/).

**Why does the `full` tier run a vendor install script on first activation?**
It does, for Claude Code specifically (and anything you declare via `atelier.nativeInstallers`). See [SECURITY.md](SECURITY.md)'s scope section for what that means.

## Docs

|                                                    |                                                                             |
| -------------------------------------------------- | --------------------------------------------------------------------------- |
| [ARCHITECTURE.md](ARCHITECTURE.md)                 | The quality bar, how the framework composes, extension points, drift guards |
| [CHANGELOG.md](CHANGELOG.md)                       | One line per release, linking its full notes                                |
| [GLOSSARY.md](GLOSSARY.md)                         | The shared vocabulary: Config, Host, Feature, Tier                          |
| [docs/setup/](docs/setup/README.md)                | First-time setup, per platform                                              |
| [docs/options.md](docs/options.md)                 | Every `atelier.*` option, generated from the code                           |
| [docs/configs.md](docs/configs.md)                 | Every Config, and the features each Tier turns on                           |
| [docs/tools.md](docs/tools.md)                     | What each feature installs                                                  |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Common first-boot failures                                                  |
| [templates/default/](templates/default/)           | What `nix flake init -t` scaffolds: a flake, a Config module, sops examples |
| [docs/adr/](docs/adr/)                             | Decisions that were hard to reverse, and the alternatives considered        |
| [CONTRIBUTING.md](CONTRIBUTING.md)                 | Consuming vs. contributing, local validation, PR standards                  |

## Contributing

New to the codebase? Issues labeled
[`good first issue`](https://github.com/cdprice02/nix-atelier/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22)
are small and self-contained. For the bigger picture of where this is
heading, see the [milestones](https://github.com/cdprice02/nix-atelier/milestones).
See [CONTRIBUTING.md](CONTRIBUTING.md) for what kind of change belongs in a
PR here versus in your own `flake.nix`.
