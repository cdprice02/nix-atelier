# Run from the repository root: the GIF is written into this checkout.
repo="$PWD"
if [ ! -f "$repo/flake.nix" ] || [ ! -d "$repo/docs/assets" ]; then
  echo "error: run 'nix run .#demo' from the nix-atelier repository root." >&2
  exit 1
fi
system="$(nix eval --impure --raw --expr 'builtins.currentSystem')"
work="$(mktemp -d)"
trap 'chmod -R u+w "$work"; rm -rf "$work"' EXIT
mkdir -p "$work/config" "$work/home/.cache/tmp" "$work/home/.local/state/nix/profiles"

# A scratch flake importing flakeModules.default, the way a consumer does.
cat > "$work/config/flake.nix" <<NIX
{
  inputs = {
    nix-atelier.url = "path:$repo";
    flake-parts.follows = "nix-atelier/flake-parts";
  };
  outputs =
    inputs@{ flake-parts, nix-atelier, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ nix-atelier.flakeModules.default ];
      systems = [ "$system" ];
      atelier = {
        identity = {
          username = "yourusername";
          name = "Your Name";
          email = "you@example.com";
          github.user = "yourgithubname";
        };
        configs.home.minimal = {
          system = "$system";
          modules = [ { home.stateVersion = "25.05"; atelier.tier = "minimal"; } ];
        };
        configs.home.full = {
          system = "$system";
          modules = [ { home.stateVersion = "25.05"; atelier.tier = "full"; } ];
        };
      };
    };
}
NIX

# A scratch HOME has no nix.conf, no earlier generation and no real
# username, so the recording shows nothing of the machine it ran on.
# Nix's fetcher cache stays the real one, so inputs aren't downloaded again.
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export HOME="$work/home" TMPDIR="$work/home/.cache/tmp" USER=yourusername
export NIX_CONFIG="experimental-features = nix-command flakes"
cd "$work/config"
echo "Building the minimal baseline generation..." >&2
nix build --profile "$HOME/.local/state/nix/profiles/home-manager" \
  .#homeConfigurations.minimal.activationPackage
# Builds full off camera, so the recording is the diff, not the build.
echo "Building full..." >&2
nh home switch -n -c full . > /dev/null 2>&1
printf '%s\n' \
  '#!/bin/sh' \
  "printf '\033[2m%s\033[0m\n' '# a machine on the minimal tier, moving to full'" \
  'sleep 1.2' \
  "printf '\033[1;32m\$\033[0m %s' 'nh home switch -n -c full .'" \
  'sleep 0.6; echo' \
  'nh home switch -n -c full .' \
  'sleep 2' > "$work/demo.sh"
chmod +x "$work/demo.sh"
echo "Recording..." >&2
TERM=xterm-256color SHELL=/bin/sh asciinema rec --overwrite -q \
  --window-size 120x30 -i 1.5 -c "$work/demo.sh" "$work/raw.cast" > /dev/null
python3 -I "$DEMO_RETIME" "$work/raw.cast" "$work/demo.cast" "$HOME"
agg --font-dir "$DEMO_FONTS" --font-family "FiraCode Nerd Font Mono,Noto Emoji" \
  --font-size 14 --last-frame-duration 8 "$work/demo.cast" "$repo/docs/assets/nh-switch.gif" > /dev/null
echo "docs/assets/nh-switch.gif recorded." >&2
