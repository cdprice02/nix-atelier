# Changelog

Short version history. The full story for each release, with the actual
reasoning behind each change, lives in its
[GitHub Release](https://github.com/cdprice02/nix-atelier/releases) notes;
this file exists so the version list itself, and what each one meant, is
somewhere you don't have to leave the repo to find.

See [CONTRIBUTING.md](CONTRIBUTING.md#releases-and-versioning) for what
actually constitutes a release here, and
[docs/migrating-to-v3.md](docs/migrating-to-v3.md) if you're on v2 and
upgrading.

## Unreleased

- The skills submodule is rebased onto upstream `mattpocock/skills` main: its
  54 newer commits are in (new `wayfinder`, `implement-spec`, `retro`
  revisions, `to-tickets` and `domain-modeling` changes, among others) and
  the fork's eight own commits sit on top; none was made unnecessary.
  `just link-skills` promotes the same set of skills under the same names.

## [v5.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v5.1.0) -- checkup

2026-12-09

A switch that partly fails now says so, and the new `atelier-doctor` command
reports what has drifted since: checkout, links, installers, secrets, default
browser and token expiry.

The tmux status line shows the date as a calendar reads it, `Dec 8 '26`, in
place of `08-Dec-26`.

A `configRepos` clone that fails (typically a fresh machine whose SSH key is
not on GitHub yet) no longer aborts the switch: it is recorded in the shared
failure report, so every link is still made and the switch then names the
clone as failed. github.com's host key is now seeded into `~/.ssh/known_hosts`
when missing, so the first SSH clone and the private submodule fetch no
longer stop at a host-key prompt. The clone also runs in SSH batch mode, so a
missing key fails at once instead of waiting on a prompt.

New `atelier-doctor` command, installed on every config. It reports a checkout
that is missing, on a rev other than the one the config pins, or dirty, and
each link into the checkout (`~/.claude`, `~/.config/nvim`, the gitalias
include) that does not resolve: one line per problem, non-zero exit. It is
generated from the config, so it checks what the framework actually set up;
features declare their links in the new `atelier.doctor.checkoutLinks`, and
further checks go in `atelier.doctor.checks`. See ADR 0004.

`atelier-doctor` also asks GitHub, GitLab and Jira whether each token in your
environment (`GITHUB_PERSONAL_ACCESS_TOKEN`, `GITLAB_ACCESS_TOKEN`,
`JIRA_PAT`) is still valid, and reports an expired, revoked or soon-to-expire
one (within 14 days; `ATELIER_DOCTOR_EXPIRY_DAYS` changes that). GitLab and
Jira are skipped until `atelier.doctor.online.gitlab.url` /
`.jira.url` name a host; the variable names are options too. Tokens are never
printed. These checks are on by default; `atelier-doctor --offline` skips
them for one run, and `atelier.doctor.online.enable = false` turns them off
for a machine.

`atelier-doctor` also checks that each native-installer binary (Claude Code and
every `atelier.nativeInstallers` entry) is installed, that every secret in
`atelier.sops.secrets` was decrypted (presence only: no value is read or
printed), and on macOS that the default browser is the one
`atelier.gui.defaultBrowser` selects.

A failed activation step now fails the switch, at the end. The native
installers, the private submodule fetch, the rustup toolchains, ssh-keygen and
the macOS default browser used to print a warning and let the switch exit 0,
so a broken machine looked healthy. Each now records itself in one shared
place (`modules/lib/activation-failures.nix`); every other step still runs and
every link is still made, then the switch exits non-zero and lists each failed
step by name. The installer's retry advice says to switch again rather than
`just switch`, which on a consumer machine applies this repo's own example
config.

Every darwin config now turns on the macOS application firewall with stealth
mode, so the machine no longer answers unsolicited probes. The firewall was
previously left off.

The `atelier-doctor` flake check now builds its fixture repo inside the
build's own temp dir instead of a fixed `/tmp/doctor-fixture`, so a failed run
no longer leaves a root-owned directory that breaks every later run.

fnm now has a `default` node alias, pointing at the pinned Node. Without one,
every shell's fnm multishell link dangled and `node` did not resolve in a
fresh shell. A switch creates the alias only when it is absent or already a
store path, so a version chosen with `fnm default` is kept.

tmux-sessionizer now manages sessions, not just opens them. Sessions that
tmux-continuum restored for a host or repo no longer in the config used to
linger forever; each open of the picker now kills detached sessions whose
directory is gone, whose project left the search roots, or that run `ssh` for
a removed host. Attached sessions, `main`, and scratch shells are left alone.

The picker flags running sessions in tmux's own vocabulary (`*` running, `-`
the previous session), and `ctrl-x` kills the highlighted entry's session
(never the current one) and refreshes the list in place. The docs now credit
the flow as an adaptation of ThePrimeagen's.

Fixed: the darwin default-browser step compared and passed `duckduckgo`, but
`defaultbrowser` names DuckDuckGo `browser`, so it never matched, never set
it, and warned on every switch. The option value stays `duckduckgo`; the
handler name is mapped internally.

ssh now offers only the configured identity to every host (`IdentitiesOnly`
was set for github.com alone), so servers that count each offered agent key
no longer lock you out before the right one is tried.

Evaluating a config no longer prints deprecation warnings: the modules read
`stdenv.hostPlatform.isDarwin`/`isLinux` instead of the deprecated
`stdenv.isDarwin`/`isLinux`, and the formatter package is the renamed `nixfmt`. The tool catalog
entry and docs follow.

Minor: new `atelier.doctor.*` options, no schema change.

## [v5.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v5.0.0) -- silicon

2026-12-02

macOS is Apple Silicon only, and a new Mac needs nothing installed by hand:
Homebrew comes from Nix, Spotlight finds Nix-installed apps, and removing a
cask from the list uninstalls it.

x86_64-darwin is dropped, as [ADR 0002](docs/adr/0002-x86_64-darwin-is-frozen-best-effort.md)
announced; see [ADR 0003](docs/adr/0003-intel-macs-are-dropped.md). Every
system now rides one rolling release pair, so the `nixpkgs-darwin`,
`home-manager-darwin`, `nix-darwin-x86`, `nix-x86-darwin` and
`sops-nix-darwin` inputs are gone.

Major, with a migration note:

- **Intel Macs:** stay on v4.6.0, the last release that supports
  x86_64-darwin. A `configs.darwin.<name>.system = "x86_64-darwin"` entry
  fails evaluation on v5.
- **Config name:** this repo's own Apple Silicon darwin config is now
  `full-darwin` (it was `full-darwin-aarch64`; the Intel `full-darwin` is
  gone). `just switch` appends `-darwin` on macOS.
- **Formatters:** `nix fmt` now takes its tools from rolling `nixpkgs`
  rather than the 25.05 pin, so formatter versions advance with `just update`.
- **Homebrew cleanup is declarative again:** `homebrew.onActivation.cleanup`
  is `"uninstall"`, so removing a formula or cask from `brews`/`casks`
  uninstalls it on the next switch. It had been `"none"` because Homebrew 7
  removed `brew bundle --cleanup`; current nix-darwin passes
  `--force-cleanup` instead. Anything installed with `brew install` by hand and
  absent from the lists is uninstalled by the next switch: add it to
  `systemConfig.homebrew.brews`/`casks` first. A hand-installed formula
  that Homebrew has since removed (such as `openssl@1.1`) fails the cleanup
  pass, and with it the switch: `brew uninstall` it before switching.
- **Homebrew is installed from Nix** through
  [nix-homebrew](https://github.com/zhaofengli/nix-homebrew), so a new Mac needs
  no manual Homebrew install. A Mac that already has a hand-installed Homebrew
  is migrated on the first switch (`autoMigrate`): the Homebrew repository is
  replaced and installed packages are kept. Taps are mutable, so `brew tap`
  still works; it is a pinned Homebrew, not a declarative tap set.
- **Spotlight and Launchpad find Nix-installed apps** through
  [mac-app-util](https://github.com/hraban/mac-app-util) trampolines in
  `~/Applications/Home Manager Trampolines` (and `/Applications/Nix Trampolines`
  for system apps). The hand-rolled `mkalias` activation is gone.
- **`lib.mkConfigs` inputs:** `mac-app-util` and `nix-homebrew` are new flake
  inputs, used by darwin configs only; they reach a consumer through this
  flake, with no change to the consumer's own `inputs`.
- **`hm-compat.nix`:** the helpers keep their names and signatures but emit
  only the current Home Manager spellings.

Fixed:

- **Default browser on a first switch:** a browser cask installed in the
  same switch is registered with LaunchServices before `defaultbrowser`
  runs, and a failure to set it now warns instead of failing activation
  (the next switch retries). Since v4.5.0 a fresh Mac's first switch
  failed with "duckduckgo is not available as an HTTP handler".

## [v4.6.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.6.0) -- keyring

2026-12-01

GUI configs install the Bitwarden desktop app next to the `bw` CLI: darwin
through the `bitwarden` Homebrew cask (macOS 12 or newer), Linux GUI through
nixpkgs `bitwarden-desktop`. Headless configs gain nothing.

Minor: GUI configs install one more app; no schema change.

## [v4.5.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.5.0) -- doorstep

2026-12-01

A new machine goes from nothing to its first switch with one script, and the
darwin layer keeps what makes a Mac work while taste moves to your own flake.

`configs.darwin.<name>.systemConfig` takes an inline nix-darwin module,
merged after `system/darwin.nix`, so a consumer adds Homebrew casks,
`system.defaults` values or `networking.hostName` from its own flake.
`extraConfig` still reaches Home Manager only.

A `tailscale` feature in the `full` tier (#253). darwin configs install the
`tailscale-app` Homebrew cask, NixOS configs enable `services.tailscale`, and
standalone Home Manager configs install nothing: the daemon needs root and a
system service. Features can now carry a system-level half
(`system = { darwin; nixos; }` in `modules/features.nix`), selected and
excluded together with the Home Manager half.

Joining a personal tailnet is on by default in `full`; a machine that must not
do so sets `features.exclude = [ "tailscale" ]`.

`bootstrap.sh` takes a fresh machine to its first switch: it installs Nix
with the upstream installer (multi-user on macOS and on Linux with root and
systemd, single-user without systemd, under nix-user-chroot without root),
fetches your config flake with `--repo` or `--from`, clones nix-atelier over
HTTPS at the tag your flake pins, and runs the right `nh` switch. It stops
with instructions for the age key and for registering the generated SSH key.
`docs/bootstrap.md` is reorganized by OS, script first with the manual steps
as a fallback, and the bootstrap smoke test now runs the script (#254).

`atelier.gui.defaultBrowser` picks the default browser on GUI configs and
every GUI config now installs Chrome. darwin defaults to DuckDuckGo (cask),
set during activation with `defaultbrowser`, which asks macOS only when the
handler differs, so the confirmation dialog appears once. Linux GUI defaults
to `google-chrome` on x86_64-linux and `chromium` on aarch64-linux, through
`xdg.mimeApps`.

`system/darwin.nix` now ships functional defaults only. New: tap to click
and right click on the trackpad, and `nix.optimise.automatic` alongside the
weekly gc.

### Moved to consumers

These settings were removed from the framework as taste. To keep one, copy
it into `systemConfig` (the Homebrew entries are `homebrew.brews` and
`homebrew.casks`):

- `system.defaults.NSGlobalDomain.AppleInterfaceStyle = "Dark"`
- `system.defaults.NSGlobalDomain.ApplePressAndHoldEnabled = false`
- `system.defaults.NSGlobalDomain.KeyRepeat = 6`
- `system.defaults.NSGlobalDomain.InitialKeyRepeat = 15`
- `system.defaults.NSGlobalDomain."com.apple.mouse.tapBehavior" = 1`
  (superseded by the trackpad default)
- `system.defaults.dock`: `autohide = false`, `show-recents = false`,
  `launchanim = true`, `mru-spaces = false`, `orientation = "bottom"`,
  `tilesize = 48`
- `system.defaults.finder.AppleShowAllFiles = true`
- `system.defaults.finder.CreateDesktop = false`
- `system.defaults.finder.FXPreferredViewStyle = "clmv"`
- `system.defaults.finder.NewWindowTarget = "Home"`
- `system.defaults.loginwindow.LoginwindowText = "May the odds be ever in your favor."`
- `system.defaults.menuExtraClock.ShowSeconds = true`
- `system.defaults.screensaver.askForPasswordDelay = 10`
- Homebrew brew `screenresolution`
- Homebrew cask `logitech-options`

Minor: new optional `systemConfig` and `atelier.gui.defaultBrowser` fields, a
new feature in `full` and a new root-level script. Existing consumers evaluate
unchanged apart from the removed settings above and the browsers GUI configs
now install.

## [v4.4.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.4.1) -- tether

2026-10-29

New windows and splits in an `atelier.tmux.sshSessions` session now run
`ssh <host>` too, instead of a local shell at `$HOME`: the sessionizer sets
the session's `default-command`, and re-sets it on every open so a resurrect
restore re-arms it (#245). Those hosts also get `ControlMaster` multiplexing,
so extra panes reuse one connection.

Patch: no schema change.

## [v4.4.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.4.0) -- waypoint

2026-10-28

tmux-sessionizer reaches places that are not a repo. A `~ (home)` entry
opens the `main` session at `$HOME` (also `prefix h`), a typed name that
matches nothing becomes a scratch session, and the new
`atelier.tmux.sshSessions` option adds one session per ssh host alias (#243).

Session autosave works again: tmux-continuum hooks `status-right`, and the
config set `status-right` after loading it, which deleted the hook. Resurrect
now also captures pane contents and restores `ssh`. The claude, gitalias and
skills submodule pointers move; flake inputs are refreshed (#242). Closes #211.

Minor: new `atelier.tmux.sshSessions` option; no schema change.

## [v4.3.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.3.0) -- stopwatch

2026-10-23

macOS has no `timeout`, and Claude Code shells out to it often. Every darwin
config now installs Homebrew `coreutils` and exposes a `timeout` command that
runs `gtimeout`, without putting GNU `gnubin` ahead of the BSD tools (#239).

Minor: new darwin-wide Homebrew formula; no schema change.

## [v4.2.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.2.1) -- ceiling

2026-10-22

The claude config defaults to `opusplan`: Opus plans, Sonnet implements.
Every subagent is capped at Sonnet whatever the parent model, by
`CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` alongside the existing
`CLAUDE_CODE_SUBAGENT_MODEL=sonnet` (#237).

Patch: no schema change; the claude submodule pointer moves.

## [v4.2.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.2.0) -- chroot

2026-10-21

Secrets activate on machines without a user systemd, such as an HPC login
node running Home Manager inside nix-user-chroot. Setting
`atelier.sops.userSystemd = false` runs the sops-nix install script
directly during activation, skips the user-service restart, and renders
secrets under `$XDG_STATE_HOME/sops-nix/secrets.d` (#235, closes #210).

Every profile gets `yq` (the Go one, for YAML, JSON and TOML) next to `jq`.
`lang-node` pins Node 24 and adds pnpm, with `PNPM_HOME` on the session
path so `pnpm add -g` works without `pnpm setup` editing rc files (#233).
The shared skills submodule picks up the Node package-manager rules (#234).

Minor: `atelier.sops.userSystemd` is a new option, defaulting to the
existing behavior; `lang-node` moves from the nixpkgs default Node to 24.

## [v4.1.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.1.1) -- glyphs

2026-10-19

Alacritty renders in FiraCode Nerd Font Mono, so file-type icons in oil
and devicons come from the configured font instead of an OS fallback. On
Linux, fontconfig is enabled: without it Alacritty couldn't find any of
the profile's fonts (#230). Alacritty also opens opaque and maximized,
with 50,000 lines of scrollback to match tmux, copy-on-select, a steady
block cursor, and the mouse hidden while typing (#228).

Every switch in the README, bootstrap guide and template goes through nh,
first applies included (#229). The template carries the private-config
example as a `work` config (#227), and the README shows nh's diff before
activating, re-recorded each release by `just demo` (#231).

Patch: no option or schema change.

## [v4.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.1.0) -- comma

2026-10-19

The README quickstart now works from a clean machine: a single-user Nix
install never put `nix` on PATH, so step 2 failed with
`nix: command not found` (#222).
Intel Macs are supported best-effort: they stay frozen on nixpkgs 25.05
until v5 drops them, and `docs/adr/0002` records why (#215).

Three bugs found on real machines are fixed (#212). A
`configs.<kind>.<name>` entry takes an optional `username`, for machines
whose login name differs from `identity.username` (an LDAP-backed HPC
node). A failing `ssh-keygen` warns instead of aborting the switch. Nested
login shells on Debian and SUSE get the Nix profile's bins on PATH, where
the vendor script returned early.

Nix itself moves to patched releases for the 2026-10-13 advisory: 2.34.9
from nixpkgs on Linux, NixOS and Apple Silicon (#223), and a separately
pinned 2.31.6 daemon on Intel Macs, whose 25.05 release ships 2.28.5
and gets no more updates (#215).

Two additions. An opt-in `nix-index` feature
(`features.extra = [ "nix-index" ]`) adds comma, so `, cowsay` runs a tool
without installing it, and names the package behind an unknown command;
not available on Intel Macs (#225). In a checkout of this repo,
`just audit` lists known CVEs in what the machine runs, using vulnix (#224).

CI builds aarch64-linux on native arm64 runners instead of QEMU (#214),
and the weekly `flake.lock` PR now runs every profile build and posts a
closure diff before it can merge (#221). Its first run caught a
Home Manager change that broke an internal check (#220).

Minor: `username` is a new optional field and `nix-index` a new opt-in
feature; no existing `mkConfigs` call changes behavior.

## [v4.0.2](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.2) -- sops-pair

2026-10-17

v4.0.1's single sops-nix pin fixed x86_64-darwin but broke every other
system with `atelier.sops.file` set: that commit builds with
`buildGo125Module`, which rolling nixpkgs has removed. sops-nix is now a
release pair like nixpkgs and home-manager: x86_64-darwin gets the pinned
`sops-nix-darwin` (following `nixpkgs-darwin`), every other system the
rolling `sops-nix`. A new `sops-install-secrets` check evaluates the
package on every system and builds it on x86_64-darwin, so either mismatch
now fails `flake-check`.

Patch: no option or schema change.

## [v4.0.1](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.1) -- sops

2026-10-17

v4.0.0 doesn't build on x86_64-darwin when `atelier.sops.file` is set.
The `flake.lock` update (#193) moved sops-nix past the commit that builds
`sops-install-secrets` with `buildGo125Module`; later commits use the
default `buildGoModule` and require go 1.26, but x86_64-darwin's pinned
25.05 nixpkgs ships go 1.24. sops-nix is now pinned to that last
compatible commit, until x86_64-darwin moves off 25.05. CI didn't catch it:
its profiles leave `atelier.sops.file` unset, so sops-nix stays inert and
`sops-install-secrets` is never built there.

Patch: no option or schema change.

## [v4.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v4.0.0) -- toolchains

2026-10-17

Rust toolchains move from rust-overlay into rustup (#205). `lang-rust` now
installs rustup, whose proxies honor a project's `rust-toolchain.toml` and
keep several channels side by side; a floating overlay nightly did neither.
Two new options choose what activation installs: `atelier.rust.toolchains`
(default `[ "stable" ]`) and `atelier.rust.defaultToolchain` (default
`"stable"`). A missing toolchain is installed with clippy, rustfmt, rust-src
and rust-analyzer; an installed one is never updated on switch
(`rustup update` does that), and a failed download warns instead of
aborting. `rust-analyzer` is a wrapper that always runs the default
toolchain's analyzer, so a project whose pin omits the component still gets
one. `docs/adr/0001-rustup-manages-rust-toolchains.md` records the
trade-off: toolchains now live in `~/.rustup`, outside the store.

The official Bitwarden CLI, `bw`, replaces `rbw` in `base` (#203), after
rbw stopped logging in to bitwarden.com. On darwin it wraps Bitwarden's
prebuilt `bw-oss` binary, held at 2026.8.0 because 2026.9.x crashes on
unlock against bitwarden.com; Linux keeps nixpkgs' build. `bw` has no
agent: `export BW_SESSION="$(bw unlock --raw)"` per shell, and
`rbw get <item>` becomes `bw get password <item>`.

The `copilot` feature and its `config/copilot` submodule are gone (#204). A
new `atelier.obsidianVault` option (default `~/repos/obsidian`, `null`
unsets) exports `OBSIDIAN_VAULT`, which moves out of Claude Code's
`settings.json`, where `$HOME` never expanded. The `claude` and `skills`
submodules move forward (em-dash and commit-message hooks, tiered skill
visibility, the commit and vault skills in the fork), and `just sync` now
relinks skills afterwards.

Major, for three breaking changes: a config listing `copilot` in
`features.extra` fails evaluation (`features.exclude` entries are
harmless, but dead); `pkgs.rust-bin` is no longer in the package set; and
the default Rust toolchain is stable, not nightly. Set
`atelier.rust.defaultToolchain = "nightly"` (and list it in
`atelier.rust.toolchains`) to keep the old default. Also: `flake.lock`
moves forward (#193).

## [v3.2.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.2.1) -- remote

2026-10-05

Two small changes found by moving four real machines (a Mac, a WSL
instance, an HPC login node and two Raspberry Pis) onto v3.2.0.

Fira Code and its Nerd Font variant move from `shell-tools` to `gui-base`,
so only GUI profiles install them (#196). A headless `minimal` +
`shell-tools` config (an SSH-only Pi, a WSL instance whose terminal is on
the Windows side) previously could only drop them by excluding
`shell-tools` entirely; the terminal that renders the glyphs is on the
client anyway.

caret's directory segment turns magenta in an SSH session, in bash, zsh and
fish, and stays blue locally (#199). caret shows no hostname by design, so a
remote prompt used to look identical to a local one. An explicit
`CARET_COLOR_DIR` still wins, and an nmt test pins the setting ahead of
caret's own source, since caret reads it only once.

Patch rather than minor: no new option and no `lib.mkConfigs` schema
change. A headless profile does lose two packages it had no use for.

## [v3.2.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.2.0) -- neovim

2026-10-05

Neovim becomes the daily-driver editor: a new `neovim` feature (in `full`)
installs it with every language server, formatter and build tool its config
needs, and links the new `config/nvim` submodule
([cdprice02/nvim-config](https://github.com/cdprice02/nvim-config), modeled
on ThePrimeagen's) to `~/.config/nvim`, live-editable like `config/claude`.
`EDITOR`/`VISUAL` become `nvim` wherever the feature is on. `tmux` turns
Neovim-friendly (true color, no Esc delay, focus events, OSC 52 clipboard,
vi copy mode) and gains `tmux-sessionizer` (`prefix f`), a Claude Code split
(`prefix C`) and a lazygit popup (`prefix g`); `lang-python` adds `jupytext`
(#175). No schema change: a consumer that doesn't want it drops `neovim` via
`features.exclude`.

Two macOS fixes found by actually switching a real Mac to this release
rather than trusting the build. `brew bundle --cleanup`, which
`homebrew.onActivation.cleanup = "zap"` compiles down to, was removed in
Homebrew 7.0, and since `autoUpdate` is on, Homebrew updated itself
mid-activation and then rejected the flag; `cleanup` is now `"none"` (#194).
That failure aborted activation near its end, which advanced the system
profile while leaving `/run/current-system` on the old closure and skipping
Home Manager's user activation entirely, so `docs/troubleshooting.md`
describes the half-applied state too. The cost is that Homebrew is no longer
declarative: `brew bundle cleanup --force` is the manual equivalent.

`gcc` is now Linux-only in the `neovim` feature (#192). Installing it
unconditionally put `cc`/`c++`/`gcc`/`g++` in the profile, and because the
Nix profile precedes `/usr/bin` on `PATH`, every `cc` caller on a Mac
silently moved from Apple clang to GCC 14 on a platform whose SDK expects
clang. macOS uses the clang the Xcode Command Line Tools provide instead,
which also drops 297 MB; tree-sitter parsers were confirmed compiling
against it on a real Intel Mac.

Also: the `claude` and `skills` config submodules move forward (permission
rules culled, auto mode, a context/cache statusline, upstream skills merged),
and `just link-skills` now prunes skill symlinks left dangling by an
upstream removal, which its `-e` guard had been skipping precisely because
they were broken.

## [v3.1.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.1.1) -- follow-up

2026-10-01

One real bug, found by reviewing v3.1.0 after it shipped:
`features.extraSystemModulePaths` was accepted on a `configs.home` entry
and then silently ignored (#187). A standalone Home Manager config has no
system module layer for it to extend, so a path set there went nowhere; it
is now a hard evaluation error instead. Tagged patch rather than major
despite removing a field from the schema: the field only existed on that
kind for two days, never had any effect, and any call that set it was
already not getting what it asked for.

Also: inline issue-number references are gone from code comments and docs
(#188), where they read as framework-internal history to anyone consuming
this as a flake input, and three documentation gaps v3.1.0 left behind are
closed (#189) -- `config/skills` in the repo layout, and per-config
`features` in both `docs/profiles.md` and `templates/default/flake.nix`.

## [v3.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.1.0) -- per-machine

2026-09-29

New capability, no breaking schema change: `configs.<kind>.<name>.features`
(#171) lets two configs in one `mkConfigs` call diverge (a laptop with k8s
access, a WSL work machine without) without splitting into separate calls
or hand re-importing a feature module. `atelier.checkoutPath` (#149) makes
the local framework checkout path configurable, so `claude`/`copilot`/
`git-tools` work for a consumer whose checkout isn't at `~/.nix-atelier`.

Rust moves to a single floating nightly toolchain (`rustc`, `cargo`,
`clippy`, `rustfmt`, `rust-analyzer`, `rust-src`, all one build), replacing
the stable+nightly split and the `RUST_SRC_PATH` workaround it needed.
`watchexec`/`cargo-seek`/`cargo-generate`/`cargo-shear` join the Rust
toolkit; `cargo-watch` drops. `config/skills`, a 4th submodule (a fork of
mattpocock/skills), adds `just link-skills` to symlink its promoted skills
in. `websocat` joins the `k8s` feature, for the parts of Home Assistant's
API that are websocket-only. `kiro-cli` invocations default to `--v3`
(#172).

Also fixed: the weekly `flake.lock` update had been silently failing for a
month (`nmt`'s input pinned a tag as a bare ref, which Nix resolves as a
branch first). A repo-wide structural and comment pass (#143) extracted
`lib/mkProfile.nix` and `lib/tool-catalog-drift.nix` out of `flake.nix`,
deleted two blocks of dead code, and trimmed the handful of comments that
turned out to be genuinely stale rather than load-bearing.

## [v3.0.1](https://github.com/cdprice02/nix-atelier/releases/tag/v3.0.1) -- patch

2026-08-19

Two fixes, no schema change: rust-analyzer can resolve `std` again
(`RUST_SRC_PATH` points it at the real `rust-src`, not the sysroot's own
copy, which never ships it), and `build-darwin` retries a transient
checkout failure instead of going red over a one-off TLS blip on the
runner.

## [v3.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v3.0.0) -- consumable

2026-08-18

The point this stopped being something you fork, and became something you
depend on: `lib.mkConfigs`, called from your own `flake.nix`, is now the
only path. `user.nix` and `--impure` are gone entirely,
`templates/default/flake.nix` (`nix flake init -t github:cdprice02/nix-atelier`)
replaces fork-and-edit, NixOS joins as a third config kind, and real
coverage (activation scripts, a real `darwin-rebuild switch` in CI,
`secrets-sops.nix`) replaces several previously-unasserted mechanisms. See
[docs/migrating-to-v3.md](docs/migrating-to-v3.md) if you're upgrading a
v1/v2 fork.

## [v2.1.0](https://github.com/cdprice02/nix-atelier/releases/tag/v2.1.0) -- proven

2026-08-11

CI stopped taking the framework's word for it and started running it: a
real activation-then-upgrade smoke test (not just a closure build), a
four-system `flake-check` matrix (darwin and aarch64-linux previously had no
nmt coverage in CI at all), every formatter/linter collapsed into one
`treefmt.nix` invocation, and `just switch` gained a diff-before-activate
preview via `nh`.

## [v2.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v2.0.0) -- extensible

2026-08-11

The point this stopped being something you fork and edit, and became
something you fork and *configure*: `extraFeatures`/`excludeFeatures`/
`extraModulePaths` as real extension points, native installers and private
config-repo clones moved from hardcoded to user-declared, and secrets moved
out of this (public) repo's own history entirely. Renamed `nix-config` ->
`nix-atelier` in this release.

## [v1.0.0](https://github.com/cdprice02/nix-atelier/releases/tag/v1.0.0) -- forkable

2026-07-31

Milestone marker, not a functional release: the point the documented
bootstrap sequence actually worked end to end, verified by a smoke test that
had never once passed before this. Four separate blockers fixed, each of
which made the guide unrunnable at the step it appeared.
