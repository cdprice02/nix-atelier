# The Home Manager user is keyed by username in one module,
# system/home-manager.nix; every other system module and the framework reach
# the user's config through the `hmConfig` argument or the
# `atelier.homeManager` option it provides, so a change to how the user is
# keyed is made once. Tests read the keyed attribute directly and are out of
# scope.
{ pkgs, self, ... }:
{
  hm-lookup = pkgs.runCommand "check-hm-lookup" { nativeBuildInputs = [ pkgs.gnugrep ]; } ''
    cd ${self}
    hits=$(grep -rlF 'home-manager.users' --include='*.nix' flake.nix lib modules system parts \
      | grep -vxF system/home-manager.nix || true)
    if [ -n "$hits" ]; then
      echo "home-manager.users is reached outside system/home-manager.nix:" >&2
      echo "$hits" >&2
      exit 1
    fi
    touch $out
  '';
}
