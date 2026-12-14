#!/usr/bin/env bash
# Applies a Config through nh. The first argument is the Config name, or empty
# for this Host's hostname; the rest go to nh unchanged. With --offline nh
# forwards the flag to nix, and on darwin Homebrew is told not to update or
# upgrade through its own env file, because nix-darwin renders its brew
# flags at build time and sudo drops the environment.
set -euo pipefail

config="${1-}"
[ "$#" -eq 0 ] || shift
args=("$@")
case "$config" in
-*)
    args=("$config" ${args[@]+"${args[@]}"})
    config=""
    ;;
esac

offline=0
for arg in ${args[@]+"${args[@]}"}; do
    [ "$arg" = --offline ] && offline=1
done

if [ "$(uname)" = "Darwin" ]; then
    kind=darwinConfigurations
elif [ -e /etc/NIXOS ]; then
    kind=nixosConfigurations
else
    kind=homeConfigurations
fi

# The marker tells a file this script wrote from one the user keeps.
marker="# written by just switch --offline; safe to delete"
brew_env="$HOME/.homebrew/brew.env"
wrote_env=0

finish() {
    status=$?
    trap - EXIT
    [ "$wrote_env" -eq 0 ] || rm -f "$brew_env"
    if [ "$status" -ne 0 ] && [ "$offline" -eq 1 ]; then
        echo "hint: something is not in the store; rerun without --offline" >&2
    fi
    exit "$status"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if [ "$kind" = darwinConfigurations ] && [ -e "$brew_env" ]; then
    if [ "$(head -n 1 "$brew_env")" = "$marker" ]; then
        # Left by a run that was killed before it could clean up: an online
        # switch must not inherit it.
        rm -f "$brew_env"
    elif [ "$offline" -eq 1 ]; then
        echo "error: $brew_env exists and was not written by just switch." >&2
        echo "  Move it aside, or rerun without --offline." >&2
        exit 1
    fi
fi

[ -n "$config" ] || config="$(hostname -s)"
names="$(nix eval --raw ".#$kind" --apply 'c: builtins.concatStringsSep " " (builtins.attrNames c)')"
case " $names " in
*" $config "*) ;;
*)
    echo "error: no $kind.$config in this flake." >&2
    echo "  Configs for this Host: ${names:-none}" >&2
    echo "  Pass one: just switch <name>" >&2
    exit 1
    ;;
esac

if [ "$kind" = darwinConfigurations ] && [ "$offline" -eq 1 ]; then
    mkdir -p "$(dirname "$brew_env")"
    wrote_env=1
    printf '%s\nHOMEBREW_NO_AUTO_UPDATE=1\nHOMEBREW_BUNDLE_NO_UPGRADE=1\n' "$marker" >"$brew_env"
fi

# Not exec: the trap has to run after nh returns.
case "$kind" in
darwinConfigurations) nh darwin switch ${args[@]+"${args[@]}"} -H "$config" . ;;
nixosConfigurations) nh os switch ${args[@]+"${args[@]}"} -H "$config" . ;;
# -b bk renames a file that is in the way instead of failing.
homeConfigurations) nh home switch ${args[@]+"${args[@]}"} -c "$config" -b bk . ;;
esac
