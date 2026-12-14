# Changelog

One line per release, each linking its
[GitHub Release](https://github.com/cdprice02/nix-atelier/releases), which
holds the full notes and the reasoning. [CONTRIBUTING.md](CONTRIBUTING.md#releases-and-versioning)
says what makes a release.

## Releases

- [v6.0.2](https://github.com/cdprice02/nix-atelier/releases/tag/v6.0.2) (2026-12-14), trimmed.
- [v6.0.1](https://github.com/cdprice02/nix-atelier/releases/tag/v6.0.1) (2026-12-14), firstpath.
- [v6.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v6.0.0) (2026-12-11), cutover: `flakeModules.default` replaces `mkConfigs`, features are `atelier.features.<name>`, dotfiles are pinned inputs, and setup is per platform.
- [v5.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v5.1.0) (2026-12-09), checkup: a partly failed switch says so, and `atelier-doctor` reports drift in installers, secrets, default browser and token expiry.
- [v5.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v5.0.0) (2026-12-02), silicon: macOS is Apple Silicon only; Homebrew comes from Nix and removing a cask uninstalls it.
- [v4.6.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.6.0) (2026-12-01), keyring: GUI configs install the Bitwarden desktop app next to the `bw` CLI.
- [v4.5.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.5.0) (2026-12-01), doorstep: a new machine goes from nothing to its first switch with one script.
- [v4.4.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.4.1) (2026-10-29), tether: new windows in an ssh tmux session run `ssh <host>` too.
- [v4.4.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.4.0) (2026-10-28), waypoint: tmux-sessionizer reaches non-repo places: a home entry, scratch sessions and ssh sessions.
- [v4.3.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.3.0) (2026-10-23), stopwatch: darwin configs expose a `timeout` command through Homebrew coreutils.
- [v4.2.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.2.1) (2026-10-22), ceiling: the claude config defaults to `opusplan` and caps every subagent at Sonnet.
- [v4.2.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.2.0) (2026-10-21), chroot: secrets activate on machines without a user systemd.
- [v4.1.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.1.1) (2026-10-19), glyphs: Alacritty renders in FiraCode Nerd Font Mono.
- [v4.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.1.0) (2026-10-19), comma: the quickstart works from a clean machine; Intel Macs frozen best-effort on nixpkgs 25.05.
- [v4.0.2](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.2) (2026-10-17), sops-pair: sops-nix becomes a release pair like nixpkgs and home-manager.
- [v4.0.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.1) (2026-10-17), sops: fixes x86_64-darwin builds with `atelier.sops.file` set.
- [v4.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.0) (2026-10-17), toolchains: Rust toolchains move from rust-overlay to rustup.
- [v3.2.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.2.1) (2026-10-05), remote: two small fixes from moving four real machines onto v3.2.0.
- [v3.2.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.2.0) (2026-10-05), neovim: a `neovim` feature installs the editor with its language servers and links its config.
- [v3.1.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.1.1) (2026-10-01), follow-up: `features.extraSystemModulePaths` on a home entry is rejected instead of silently ignored.
- [v3.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.1.0) (2026-09-29), per-machine: per-config `features` let configs in one `mkConfigs` call diverge.
- [v3.0.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.0.1) (2026-08-19), patch: rust-analyzer resolves `std` again; build-darwin retries a flaky checkout.
- [v3.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.0.0) (2026-08-18), consumable: `lib.mkConfigs` from your own flake replaces forking; `user.nix` and `--impure` are gone.
- [v2.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v2.1.0) (2026-08-11), proven: CI runs a real activation-then-upgrade smoke test and a four-system check matrix.
- [v2.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v2.0.0) (2026-08-11), extensible: extra and excluded features become extension points; private config repos clone from options.
- [v1.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v1.0.0) (2026-07-31), forkable: the first release: a forkable Nix framework.
