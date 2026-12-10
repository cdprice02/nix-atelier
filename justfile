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
