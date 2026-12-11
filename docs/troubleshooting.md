# Troubleshooting

Common first-boot failures and how to fix them.

______________________________________________________________________

## home-manager / nixpkgs release mismatch

**Symptom:** evaluation fails with

```text
error: Linux/WSL2 (rolling): home-manager (25.11) and nixpkgs (26.11) releases disagree.
```

**Cause:** nix-atelier pins Home Manager, nix-darwin and nixpkgs as a matched
set, and `checkReleasePair` refuses a set whose releases differ. A consumer
flake only reaches this by overriding one of them, for example a
`nixpkgs.follows` or `home-manager.follows` on the `nix-atelier` input.

**Fix:** drop the override, or move all of the overridden inputs together,
then bump the one input that carries the set:

```sh
nix flake update nix-atelier
```

______________________________________________________________________

## A newly installed tool stays shadowed, or a `sessionPath` entry is missing from `PATH`

**Symptom:** After a `switch` that adds a new entry to `home.sessionPath`
(e.g. `modules/env.nix`'s `~/.local/bin`), the new directory is missing from
`PATH` in *every* shell, including brand-new ones, while older entries are
still present. A freshly installed tool stays shadowed by an older copy
elsewhere: `command -v claude` resolves to `~/.npm-global/bin/claude` instead
of the newer `~/.local/bin/claude`, and the claude-code installer even reports
it directly:

```text
⚠ Native installation exists but ~/.local/bin is not in your PATH.
```

Opening a new terminal window does **not** fix it, which is the confusing
part.

**Cause:** not a bug in this config. Home Manager's generated
`hm-session-vars.sh` guards itself against being sourced twice per shell:

```sh
if [ -n "$__HM_SESS_VARS_SOURCED" ]; then return; fi
export __HM_SESS_VARS_SOURCED=1
```

That guard variable is **exported**, so every child process inherits it. Once
one shell has sourced an *older* version of the file, every shell descended
from it (including `zsh -l`, tmux panes, and editor terminals) sees the
guard already set and returns before applying the new `PATH`. The stale value
propagates indefinitely, which is why even a new terminal window doesn't help
if it was itself spawned from (or inherits the environment of) an
already-affected session.

**Diagnose:** compare `PATH` with and without the guard:

```sh
# stale/current PATH, whatever this shell inherited
echo $PATH

# what PATH would be if hm-session-vars.sh were sourced fresh
env -u __HM_SESS_VARS_SOURCED zsh -l -c 'echo $PATH'
```

If the two differ, the guard is the cause.

**Fix:**

```sh
# fix the current session in place
exec env -u __HM_SESS_VARS_SOURCED zsh -l
```

A genuinely new *login* session, such as a new terminal app launch or logging
out and back in, also clears it, since neither inherits environment from the
affected shell. Spawning a shell from within the affected session does not.

See `modules/env.nix`'s comment block for the related (and separate)
Linux-vs-darwin `PATH`-ordering behavior, which is often what you're checking
when this surfaces.

______________________________________________________________________

## Home Manager symlink conflict (`~/.claude` already exists)

**Symptom:** Home Manager warns about a backup file or fails to create `~/.claude`.

**Cause:** `~/.claude` exists as a real directory (e.g. from a previous manual install) rather than a symlink. `just switch` passes `backupFileExtension = "bk"` (Linux via `-b bk`, darwin via the persistent module option), so it will rename the existing path to `~/.claude.bk` instead of failing outright. A bare `nh home switch` or `home-manager switch` without `-b bk` does not get this automatic backup and will fail on the conflict instead.

**Fix:** After the switch, verify the symlink is in place:

```sh
ls -la ~/.claude   # a real directory whose entries point into the Nix store
```

If you have config in `~/.claude.bk` you want to keep, merge it into the repository your `atelier.dotfiles` source points at before deleting the backup.

______________________________________________________________________

## Home Manager "would be clobbered" errors under `~/.claude/skills` after a v5 to v6 switch

**Symptom:** the switch builds, then activation fails with `Existing file '~/.claude/skills/<name>' would be clobbered` for every skill, plus `Is a directory` from `cmp`.

**Cause:** under v5, `~/.claude` was one symlink to a live checkout (`~/.nix-atelier/config/claude`). v6 links `~/.claude` entry by entry from a pinned input, so Home Manager follows the old symlink into the checkout and finds every skill there already. Skills are directory symlinks, which `backupFileExtension` cannot move aside. `~/.config/nvim` has the same shape when it links to the old checkout, which is why the switch also reports each nvim file as "in the way" (it skips them when the contents match).

Claude Code's own state (`projects/`, `history.jsonl`, `plugins/`, `sessions/`) is git-ignored inside that checkout, so replacing the symlink naively would leave the new `~/.claude` without it.

**Fix:** quit Claude Code, then make `~/.claude` a real directory seeded with that state, and remove the nvim link. The commands only copy out of the old checkout:

```sh
set -e
src="$HOME/.nix-atelier/config/claude"
rm "$HOME/.claude"   # removes the symlink only; the checkout stays
mkdir "$HOME/.claude"
cd "$src"
git ls-files --others --ignored --exclude-standard --directory | while read -r p; do
  mkdir -p "$HOME/.claude/$(dirname "$p")"
  cp -Rp "$src/${p%/}" "$HOME/.claude/${p%/}"
done
if [ -L "$HOME/.config/nvim" ]; then rm "$HOME/.config/nvim"; fi
```

Then run `just switch` again. Switching with the old links still in place can write through them into the old checkout and leave `.bk` copies there. If that happened, `git -C ~/.nix-atelier/config/nvim checkout -- .` restores the tracked files, and the `.bk` files are safe to delete once they compare equal to them.

______________________________________________________________________

## `nix run nix-darwin -- switch` fails with "Unexpected files in /etc, aborting activation"

**Symptom:** the very first darwin apply (`sudo nix run nix-darwin -- switch --flake .#<name>`, before `darwin-rebuild` exists) fails with a list of files nix-darwin refuses to overwrite, typically `/etc/nix/nix.conf`, `/etc/bashrc`, `/etc/zshrc`.

**Cause:** these files already exist from macOS's own defaults (`/etc/bashrc`, `/etc/zshrc`) or from step 1's Nix installer (`/etc/nix/nix.conf`), and nix-darwin refuses to silently clobber content it doesn't recognize as its own on a first activation.

**Fix:** exactly what the error message says: rename each listed file by appending `.before-nix-darwin`, then rerun the apply command.

```sh
sudo mv /etc/nix/nix.conf /etc/nix/nix.conf.before-nix-darwin
sudo mv /etc/bashrc /etc/bashrc.before-nix-darwin
sudo mv /etc/zshrc /etc/zshrc.before-nix-darwin
```

nix-darwin regenerates all three from your config on the switch that follows. This is a one-time, first-activation-only step: every later switch manages these files itself and won't hit this again.

______________________________________________________________________

## `darwin-rebuild switch` fails at "Homebrew bundle" with "Calling the `--cleanup` switch is disabled"

**Symptom:** activation runs most of the way and then stops at the Homebrew step:

```text
Homebrew bundle...
Error: Calling the `--cleanup` switch is disabled! There is no replacement.
```

The Host is then half-applied: `/nix/var/nix/profiles/system` has advanced but `/run/current-system` has not, and Home Manager's user activation never ran.

**Cause:** Homebrew 7.0 removed `brew bundle --cleanup`. An older nix-darwin compiles `homebrew.onActivation.cleanup = "uninstall"` or `"zap"` down to that switch. Current nix-darwin passes `--force-cleanup` instead, so an up-to-date nix-atelier (which pins both) does not hit this.

**Fix:** run `just update` (or update your flake's `nix-atelier` input) so nix-darwin is current, then rerun `nh darwin switch -H <name> .`. Pinning an old nix-darwin in your own flake brings the error back; as a stopgap set `homebrew.onActivation.cleanup = "none"` in the Config's `systemModules`, which leaves removed casks installed.

______________________________________________________________________

## SSL errors from curl, AWS CLI, Python requests, or npm behind a TLS-inspecting proxy

**Symptom:** certificate-verification failures from Nix-managed tools specifically (system-packaged tools work fine), typically on a corporate network.

**Cause:** `env.nix` points Nix-managed tools at the system CA bundle (`SSL_CERT_FILE`, `NODE_EXTRA_CA_CERTS`, `REQUESTS_CA_BUNDLE`, all Linux/WSL2 only) because they don't inherit the system trust store the way distro-packaged binaries do. If the proxy's root CA isn't in that bundle yet, Nix-managed tools fail even though everything else on the Host is fine.

**Fix:** Install the CA into the system bundle the normal distro way (e.g. copy it into `/usr/local/share/ca-certificates/` and run `update-ca-certificates`), not into anything this repo manages. See [Linux extras](setup/linux-extras.md) for details.

______________________________________________________________________

## VS Code's rust-analyzer stops starting after an extension auto-update

**Symptom:** the rust-analyzer status bar item stays stuck, and the extension's output log shows a `Bootstrap error: rust-analyzer Language Server is not available` on startup, even though the extension is installed and was working moments before.

**Cause:** the `rust-lang.rust-analyzer` VS Code extension bundles its own standalone server binary under a version-numbered directory (e.g. `rust-lang.rust-analyzer-0.3.3033-darwin-x64/server/rust-analyzer`). When the extension auto-updates, the old version's directory is deleted, but a VS Code window opened before the update keeps running the old extension-host code in memory until the window (or its extension host) restarts. That stale code still looks for the server binary at the old, now-deleted path.

**Fix:** reload the window (**Developer: Reload Window**) or quit and reopen VS Code. To remove this failure mode rather than just clearing it once, set `rust-analyzer.server.path` in VS Code user settings to `${userHome}/.nix-profile/bin/rust-analyzer`: this points the extension at the nix-managed binary instead of its own bundled one, so an extension update can never strand it again. It also keeps rust-analyzer's proc-macro expansion on the same rustc build that compiles the workspace, since proc-macro ABI is version-sensitive.

______________________________________________________________________

## `just` or `nh` not found before the first switch

**Symptom:** `just: command not found` or `nh: command not found` on the first run.

**Cause:** Both are installed by the Config, so they are not on PATH until the first successful switch. On macOS, `darwin-rebuild` has the same limit: nix-darwin has no separate installer.

**Fix:** use the first-switch command from your platform's page in [docs/setup/](setup/README.md), which calls them through `nix run` (Linux, NixOS) or runs nix-darwin straight from the flake (macOS). Afterward, `just switch` applies a Config.

______________________________________________________________________

## Stale `Home Manager Trampolines` folder and Dock entries after updating a darwin Config

**Symptom:** a Config that was switched before the framework stopped building app trampolines still has `~/Applications/Home Manager Trampolines`, and Dock items pinned from it show a generic applet icon or a question mark.

**Cause:** every darwin Config now gets copied `.app` bundles in `~/Applications/Home Manager Apps`, whatever its `home.stateVersion`, and no trampolines. Home Manager replaces a leftover `Home Manager Apps` symlink with the real folder on its own, but the trampolines folder was written by an activation script it does not track, so nothing deletes it.

**Fix:** once, after the first switch on the new framework:

```sh
rm -rf "$HOME/Applications/Home Manager Trampolines"
```

Then remove each broken Dock item and drag the app back in from `~/Applications/Home Manager Apps`. Spotlight finds the copied apps without further steps. A Config that wants the old behaviour can set `targets.darwin.linkApps.enable = true` and `targets.darwin.copyApps.enable = false` in its own modules.
