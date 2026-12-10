#!/usr/bin/env bash
# Evaluates every Config this flake defines, without building any of them, so
# a broken module or a missing stateVersion fails in seconds. Evaluating a
# Config for another architecture needs no emulation.
set -euo pipefail

failed=0
total=0
for kind in homeConfigurations darwinConfigurations nixosConfigurations; do
    for name in $(nix eval --json ".#$kind" --apply builtins.attrNames | tr -d '[]"' | tr ',' ' '); do
        total=$((total + 1))
        echo "eval $kind.$name"
        if [ "$kind" = homeConfigurations ]; then
            attr=".#$kind.$name.activationPackage.drvPath"
        else
            attr=".#$kind.$name.config.system.build.toplevel.drvPath"
        fi
        nix eval --raw "$attr" >/dev/null || failed=$((failed + 1))
    done
done

if [ "$failed" -ne 0 ]; then
    echo "$failed of $total Configs failed to evaluate." >&2
    exit 1
fi
echo "All $total Configs evaluated cleanly."
