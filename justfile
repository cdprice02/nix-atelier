# Recipes prefixed with `_` are CI-internal plumbing, hidden from `just
# --list` by design (just's own private-recipe convention) but still
# runnable (`just _build-linux personal`) and inspectable (`just --show
# _build-linux`), not a black box, just not cluttering the everyday list.
#
# Relative paths below are bare (`.`, `docs/...`) rather than
# `{{ justfile_directory() }}`-prefixed: just runs every recipe with cwd set
# to the justfile's own directory by default, regardless of where `just` was
# invoked from (verified directly, not assumed).

default:
    @just --list

# Safe to run on any machine: every input moves together, so the
# nixpkgs/home-manager pair stays release-matched.
[group('generate')]
[doc('Re-resolve all flake inputs together, never a single input')]
update:
    nix flake update
    @echo "Inputs updated, run 'just check' before committing the lock."

# Validate flake without applying. Checks THIS system only by default: the
# `checks` output still does a handful of *real* small builds (fzf/zoxide/
# direnv, captured statically by nmt's shell-init tests), so `--all-systems`
# on a Mac would try to build `checks.x86_64-linux.*`'s real packages and fail
# for lack of a Linux builder. CI's flake-check job passes its own system
# explicitly per matrix entry instead (see .github/workflows/check.yml),
# using QEMU for the aarch64-linux entry.
#
# The whole local validation story, formatting included: `checks` carries
# `pre-commit` (treefmt: nixfmt + statix + deadnix + nixf-diagnose +
# actionlint + yamllint + mdformat, see treefmt.nix, plus the whitespace and
# merge-conflict hooks), so a green `just check` already covers it; no
# separate lint recipe needed.
[group('check')]
[doc('Full local validation: this system plus the lint checks')]
check: flake-check lint

# `system` defaults to whatever's actually running this, so local use
# (`just flake-check`, no args) is unchanged; CI's matrix passes each entry's
# target system explicitly.
[group('check')]
[doc("nix flake check for one system, as the flake-check CI job runs it")]
flake-check system=`nix eval --impure --raw --expr 'builtins.currentSystem'`:
    nix flake check --system {{ system }}

# The checks whose result does not depend on the system (eval checks, the
# style scan, formatting and hooks), as one package. CI's lint job builds it
# once; `--keep-going` reports every failing check, not just the first.
[group('check')]
[doc('System-independent checks: eval, style, formatting, hooks')]
lint:
    nix build .#lint --no-link --keep-going -L

[group('check')]
[doc('Fast: eval every profile without building')]
eval-all:
    #!/usr/bin/env bash
    set -euo pipefail
    mapfile -t linux < <({{ just_executable() }} _list-linux-profiles | jq -r '.[]')
    for p in "${linux[@]}"; do
        echo "eval homeConfigurations.$p"
        nix eval --raw .#homeConfigurations."$p".activationPackage.drvPath >/dev/null
    done
    mapfile -t darwin < <({{ just_executable() }} _list-darwin-profiles | jq -r '.[]')
    for p in "${darwin[@]}"; do
        echo "eval darwinConfigurations.$p"
        nix eval --raw .#darwinConfigurations."$p".config.system.build.toplevel.drvPath >/dev/null
    done
    mapfile -t nixos < <({{ just_executable() }} _list-nixos-profiles | jq -r '.[]')
    for p in "${nixos[@]}"; do
        echo "eval nixosConfigurations.$p"
        nix eval --raw .#nixosConfigurations."$p".config.system.build.toplevel.drvPath >/dev/null
    done
    total=$(( ${#linux[@]} + ${#darwin[@]} + ${#nixos[@]} ))
    echo "All $total profiles evaluated cleanly."

# Wraps the run in `nix develop` because the hook set and its tool versions
# come from the devShell (flake.nix's preCommitFor), which also generates the
# .pre-commit-config.yaml that `pre-commit` reads.
[group('check')]
[doc('Run every pre-commit hook over all files, inside the devShell')]
precommit:
    nix develop -c pre-commit run --all-files

# Thin wrapper over `nix fmt` on purpose: it exists so formatting is
# discoverable from `just --list` alongside every other everyday command,
# rather than being the one task you have to already know a different entry
# point for. `nix fmt` resolves to the `formatter` output (treefmt: nixfmt-
# rfc-style + statix + deadnix + mdformat, see treefmt.nix); auto-fixes,
# not just reformats: statix/deadnix apply real fixes, not only whitespace.
[group('generate')]
[doc('Format everything (nixfmt, statix, deadnix, mdformat)')]
fmt:
    nix fmt

# Every file here is generated: edit the option descriptions, package
# metadata or modules/docs-gen.nix, never the output.
[group('generate')]
[doc('Regenerate docs/profiles.md, options.md and tools.md from Nix')]
docs:
    #!/usr/bin/env bash
    set -euo pipefail
    system="$(nix eval --impure --raw --expr 'builtins.currentSystem')"
    for name in profiles options tools; do
        cp "$(nix build .#packages."$system".docs-"$name"-md --no-link --print-out-paths)" docs/"$name".md
        chmod +w docs/"$name".md
    done
    echo "docs/profiles.md, options.md and tools.md regenerated."

[private]
_list-linux-profiles:
    @nix eval --json .#homeConfigurations --apply builtins.attrNames

[private]
_list-darwin-profiles:
    @nix eval --json .#darwinConfigurations --apply builtins.attrNames

[private]
_list-nixos-profiles:
    @nix eval --json .#nixosConfigurations --apply builtins.attrNames

[private]
_build-linux PROFILE:
    nix build .#homeConfigurations.{{ PROFILE }}.activationPackage

[private]
_build-darwin PROFILE:
    nix build .#darwinConfigurations.{{ PROFILE }}.system

# Build-verified only: system.build.toplevel proves the config
# evaluates and builds, not that it has run on real hardware.
[private]
_build-nixos PROFILE:
    nix build .#nixosConfigurations.{{ PROFILE }}.config.system.build.toplevel

# Machine recipes: they apply or inspect a configuration on this machine, and
# belong to the consumer template rather than the framework's development
# tooling.

# Default profile when `just switch` is called with no argument. This repo's
# own configs are a placeholder identity: there is no per-machine
# user.nix anymore to read a preferred default from, so "full" is simply the
# literal default; pass an explicit profile name to override it.
default_profile := "full"

# Resolves a bare profile name (e.g. "full") to the config for THIS
# machine's OS and CPU, so nobody has to know the naming scheme to apply their
# own config. An explicit name is still honoured; it is just checked against
# the machine first, and warned about rather than silently built for the wrong
# platform.
#
# Applies via `nh` rather than calling darwin-rebuild/home-manager directly:
# nh prints a package/closure-size diff (build vs. running system) before
# activating, so a switch that's about to swap a toolchain or drop a package
# is visible up front instead of discovered after. Runs non-interactively by
# default; trailing args pass straight through to nh, so `just switch full -a`
# pauses for confirmation before activating, and `just switch full -n` shows
# the diff without activating anything.
[group('machine')]
[doc('Apply configuration for this machine (auto-detects OS and CPU)')]
switch PROFILE=default_profile *NH_ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    profile="{{ PROFILE }}"

    # uname -m reports arm64 on macOS and aarch64 on Linux for the same CPU.
    case "$(uname -m)" in
        arm64 | aarch64) arch=aarch64 ;;
        x86_64 | amd64)  arch=x86_64 ;;
        *) echo "error: unrecognised CPU '$(uname -m)'." >&2
           echo "  Pass an explicit profile name: just switch <profile>" >&2
           exit 1 ;;
    esac

    if [ "$(uname)" = "Darwin" ]; then
        if [ "$arch" != aarch64 ]; then
            echo "error: Intel Macs are not supported; v4.6.0 is the last release that supports them." >&2
            exit 1
        fi
        # darwinConfigurations: <name>-darwin, Apple Silicon only.
        case "$profile" in
            *-darwin) ;;
            # A Linux-style name. Appending the darwin suffix would produce
            # nonsense like full-aarch64-darwin, so refuse.
            *-aarch64)
                echo "error: '$profile' is a Linux config name; this is macOS." >&2
                echo "  Use '${profile%-aarch64}-darwin'." >&2
                exit 1 ;;
            *) profile="${profile}-darwin" ;;
        esac
        # No leading `sudo`: nh self-elevates internally when activation needs
        # root (respects $SUDO_ASKPASS), rather than requiring the whole build
        # to run as root the way a bare `sudo darwin-rebuild switch` did.
        nh darwin switch {{ NH_ARGS }} -H "$profile" .
    else
        # homeConfigurations: <profile> is x86_64-linux, <profile>-aarch64 is
        # aarch64-linux. The arch is resolved here so that on an ARM machine
        # `just switch full` does not build the *x86_64* config.
        case "$profile" in
            *-darwin)
                echo "error: '$profile' is a macOS config; this is $(uname)." >&2
                echo "  Use '${profile%-darwin}' (x86_64) or '${profile%-darwin}-aarch64' (aarch64)." >&2
                exit 1 ;;
            *-aarch64)
                [ "$arch" = aarch64 ] \
                    || echo "WARNING: $profile is the aarch64 config, but this machine is x86_64." >&2 ;;
            *)
                if [ "$arch" = aarch64 ]; then
                    profile="${profile}-aarch64"
                fi ;;
        esac
        nh home switch {{ NH_ARGS }} -c "$profile" -b bk .
    fi

# `just rebuild` is a pure alias for `switch`, kept only so muscle memory from
# the pre-`just` `darwin-rebuild` era still works. It is NOT the macOS
# counterpart to a Linux-only `switch`: `switch` dispatches by OS on its own
# (see the uname branch above), so the two are the same recipe on every
# platform.
alias rebuild := switch

# Scans what this machine is running, not a flake output: the active system
# closure where one exists (nix-darwin, NixOS; it includes the Home Manager
# generation), otherwise the standalone Home Manager generation. `-C` limits
# the scan to runtime references; vulnix's default walks the build-time
# derivation graph too and reports compilers that never ship. vulnix matches
# CVEs on package name and version, so one nixpkgs patched without a version
# bump still reports: the output is a list to triage, which is why this is a
# manual recipe and not a CI gate. Extra args pass through to vulnix (e.g. `--json`).
[group('machine')]
[doc('List known CVEs in what this machine runs (vulnix)')]
audit *VULNIX_ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -e /run/current-system ]; then
        target=/run/current-system
    else
        target="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles/home-manager"
        [ -e "$target" ] || target="/nix/var/nix/profiles/per-user/$USER/home-manager"
    fi
    if [ ! -e "$target" ]; then
        echo "error: no active system or Home Manager generation; run 'just switch' first." >&2
        exit 1
    fi
    echo "Scanning $(readlink "$target") (runtime closure)" >&2
    status=0
    nix run --inputs-from . "nixpkgs#vulnix" -- -C {{ VULNIX_ARGS }} "$target" || status=$?
    # vulnix exits 2 when it reports findings: that is this recipe's output.
    [ "$status" -eq 2 ] && status=0
    exit "$status"
