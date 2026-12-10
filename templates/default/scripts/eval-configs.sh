#!/usr/bin/env bash
# Evaluates every Config this flake defines, without building any of them, so
# a broken module or a missing stateVersion fails in seconds. Evaluating a
# Config for another architecture needs no emulation. Every Config is tried
# even after one fails, so a single run reports all of them.
set -euo pipefail

# Assigning from $(...) keeps set -e live: a flake that does not evaluate
# aborts here, instead of looking like a flake with no Configs.
shown=$(nix flake show --json)

listing=
for kind in homeConfigurations darwinConfigurations nixosConfigurations; do
    case $shown in
    *"\"$kind\":"*) ;;
    *) continue ;;
    esac
    names=$(nix eval --raw ".#$kind" --apply 'c: builtins.concatStringsSep "\n" (builtins.attrNames c)')
    while IFS= read -r name; do
        [ -n "$name" ] && listing+="$kind $name"$'\n'
    done <<<"$names"
done

failed=0
total=0
while read -r kind name; do
    [ -n "$kind" ] || continue
    total=$((total + 1))
    echo "eval $kind.$name"
    if [ "$kind" = homeConfigurations ]; then
        attr="activationPackage.drvPath"
    else
        attr="config.system.build.toplevel.drvPath"
    fi
    nix eval --raw ".#$kind.\"$name\".$attr" >/dev/null || failed=$((failed + 1))
done <<<"$listing"

if [ "$total" -eq 0 ]; then
    echo "No Configs found: nothing was evaluated." >&2
    exit 1
fi
if [ "$failed" -ne 0 ]; then
    echo "$failed of $total Configs failed to evaluate." >&2
    exit 1
fi
echo "All $total Configs evaluated cleanly."
