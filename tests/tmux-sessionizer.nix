# Runs the real tmux-sessionizer package through `--list`, the mode fzf
# re-invokes to render the picker: it must offer the home entry, each
# configured ssh host, a repo root itself, and the subdirectories of a plain
# root. Not an nmt test: nmt renders files but never executes a script.
{
  pkgs,
  system,
  mkFixture,
  tier,
  ...
}:
let
  fixture = mkFixture {
    configs.home.sessionizer = {
      inherit system;
      modules = [
        (tier "minimal")
        {
          atelier.features.tmux = {
            enable = true;
            sshSessions = [ "denali" ];
          };
        }
      ];
    };
  };
  sessionizer = lib.findFirst (
    p: (p.pname or p.name or "") == "tmux-sessionizer"
  ) null fixture.homeConfigurations.sessionizer.config.home.packages;
  inherit (pkgs) lib;
in
{
  tmux-sessionizer =
    assert sessionizer != null;
    pkgs.runCommand "check-tmux-sessionizer" { } ''
      export HOME=$PWD/home TMUX_TMPDIR=$PWD
      mkdir -p "$HOME" plain/alpha plain/beta repo/.git
      export TMUX_SESSIONIZER_DIRS="$PWD/plain:$PWD/repo"

      ${sessionizer}/bin/tmux-sessionizer --list > list.txt

      want() {
        grep -qxF -e "$1" list.txt || { echo "missing picker line: $1" >&2; cat list.txt >&2; exit 1; }
      }
      want '  ~ (home)'
      want '  ssh: denali'
      want "  $PWD/plain/alpha"
      want "  $PWD/plain/beta"
      want "  $PWD/repo"
      ! grep -qF "$PWD/plain/alpha/" list.txt || { echo "trailing slash kept" >&2; exit 1; }

      touch $out
    '';
}
