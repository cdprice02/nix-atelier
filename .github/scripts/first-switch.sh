#!/usr/bin/env bash
# Runs the first-switch commands of a setup page (docs/setup/<page>.md) on this
# machine, against a consumer flake scaffolded from templates/default.
#
# Usage: first-switch.sh <page.md> <config-name>
#
# The commands are not copied here: every fenced block tagged `sh first-switch`
# in the page is extracted and run in page order, so the page and CI cannot
# drift apart. Only what the page leaves to the reader is done here: filling in
# the identity and pointing the flake's nix-atelier input at this checkout, so
# the job tests the code under review.
set -euo pipefail

page=${1:?usage: first-switch.sh <page.md> <config-name>}
config=${2:?usage: first-switch.sh <page.md> <config-name>}
repo_root=$(cd "$(dirname "$0")/../.." && pwd)
page_path="$repo_root/docs/setup/$page"

# Prints the body of every fenced block whose info string is `sh first-switch`.
extract() {
  awk '
    /^```/ {
      if (inblock) { inblock = 0; next }
      if ($0 == "```sh first-switch") { inblock = 1; found = 1; next }
    }
    inblock { print }
    END { exit found ? 0 : 3 }
  ' "$1"
}

commands=$(extract "$page_path") || {
  echo "no \`sh first-switch\` blocks in $page_path" >&2
  exit 1
}
commands=${commands//<name>/$config}
if printf '%s\n' "$commands" | grep -E '<[a-z]+>' >&2; then
  echo "unfilled placeholder in the extracted commands" >&2
  exit 1
fi

consumer="$HOME/consumer"
mkdir -p "$consumer"
cp -R "$repo_root/templates/default/." "$consumer/"
cd "$consumer"

user=$(id -un)
sed_inplace() { if [ "$(uname -s)" = Darwin ]; then sed -i '' "$@"; else sed -i "$@"; fi; }
sed_inplace "s|username = \"yourusername\";|username = \"$user\";|" flake.nix
sed_inplace "s|github:cdprice02/nix-atelier|path:$repo_root|" flake.nix
grep -q "username = \"$user\";" flake.nix
grep -q "url = \"path:$repo_root\";" flake.nix

git init -q
git add -A

printf '%s\n' "$commands"
bash -euo pipefail -c "$commands"
