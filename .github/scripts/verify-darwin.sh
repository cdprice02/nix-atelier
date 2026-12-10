#!/usr/bin/env bash
# Checks that the first switch of a darwin Config produced what the Config
# enables, and nothing it does not. Run from the consumer flake's directory.
#
# Usage: verify-darwin.sh <config-name>
#
# Expectations come from evaluating the Config, so they follow its tier and
# features instead of assuming any.
set -euo pipefail

config=${1:?usage: verify-darwin.sh <config-name>}

flag() {
  nix eval --json ".#darwinConfigurations.$config.config.home-manager.users.$(id -un).atelier.$1"
}

# check <what> <enabled: true|false> <present: true|false>
check() {
  echo "checking $1: Config enables it = $2, installed = $3"
  if [ "$2" != "$3" ]; then
    echo "FAIL: $1 should be $([ "$2" = true ] && echo present || echo absent)" >&2
    exit 1
  fi
}

# Shown before the checks so a failure carries the evidence for diagnosing it.
for d in "$HOME/Applications" "$HOME/Applications/Home Manager Apps" "$HOME/Applications/Home Manager Trampolines"; do
  echo "== ls $d"
  ls -la "$d" 2>&1 || true
done
echo "== Alacritty bundles under the home directory and /Applications"
find "$HOME/Applications" /Applications -maxdepth 3 -iname 'alacritty*' 2>/dev/null || true

trampoline="$HOME/Applications/Home Manager Trampolines/Alacritty.app"
present=false
[ -d "$trampoline" ] && present=true
check "Alacritty trampoline (atelier.gui.enable)" "$(flag gui.enable)" "$present"

present=false
/opt/homebrew/bin/brew list --cask | grep -qx bitwarden && present=true
check "bitwarden cask (atelier.features.bitwarden.enable)" "$(flag features.bitwarden.enable)" "$present"
