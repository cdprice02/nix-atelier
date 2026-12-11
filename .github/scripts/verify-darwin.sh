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

# Home Manager copies each app into ~/Applications/Home Manager Apps.
apps="$HOME/Applications/Home Manager Apps"
echo "== ls $apps"
ls -la "$apps" 2>&1 || true

present=false
[ -d "$apps/Alacritty.app" ] && present=true
check "Alacritty app (atelier.gui.enable)" "$(flag gui.enable)" "$present"

present=false
/opt/homebrew/bin/brew list --cask | grep -qx bitwarden && present=true
# A desktop app cask installs only when the Config has a GUI.
expected=false
[ "$(flag features.bitwarden.enable)" = true ] && [ "$(flag gui.enable)" = true ] && expected=true
check "bitwarden cask (bitwarden feature and GUI enabled)" "$expected" "$present"
