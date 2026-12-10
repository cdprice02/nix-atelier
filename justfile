# Recipes prefixed with `_` are CI plumbing, hidden from `just --list`.

[private]
default:
    @just --list

# Never a single input: Home Manager and nix-darwin must move with nixpkgs.
[group('generate')]
[doc('Re-resolve all flake inputs together, never a single input')]
update:
    nix flake update
    @echo "Inputs updated, run 'just check' before committing the lock."

[group('check')]
[doc('Full local validation: this system plus the lint checks')]
check: flake-check lint

# Checks this system only: the `checks` output builds real packages, which a
# Mac cannot do for a Linux system. CI passes each matrix entry's system.
[group('check')]
[doc("nix flake check for one system, as the flake-check CI job runs it")]
flake-check system=`nix config show system`:
    nix flake check --system {{ system }}

# Everything that does not depend on the system (eval checks, the style scan,
# formatting and hooks) as one package; --keep-going reports every failure.
[group('check')]
[doc('System-independent checks: eval, style, formatting, hooks')]
lint:
    nix build .#lint --no-link --keep-going -L

[group('check')]
[doc('Fast: eval every Config without building (the template ships the same script)')]
eval-all:
    templates/default/scripts/eval-configs.sh

[group('generate')]
[doc('Format everything (nixfmt, statix, deadnix, mdformat)')]
fmt:
    nix fmt

# The generated references are never edited by hand: change the option
# description, package metadata or lib/docs-configs.nix instead.
[group('generate')]
[doc('Regenerate docs/configs.md, options.md and tools.md from Nix')]
docs:
    #!/usr/bin/env bash
    set -euo pipefail
    system="$(nix config show system)"
    for name in configs options tools; do
        cp "$(nix build .#packages."$system".docs-"$name"-md --no-link --print-out-paths)" docs/"$name".md
        chmod +w docs/"$name".md
    done
    echo "docs/configs.md, options.md and tools.md regenerated."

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
_build-linux CONFIG:
    nix build .#homeConfigurations.{{ CONFIG }}.activationPackage

[private]
_build-darwin CONFIG:
    nix build .#darwinConfigurations.{{ CONFIG }}.system

# Build-verified only: system.build.toplevel proves the config
# evaluates and builds, not that it has run on real hardware.
[private]
_build-nixos CONFIG:
    nix build .#nixosConfigurations.{{ CONFIG }}.config.system.build.toplevel
