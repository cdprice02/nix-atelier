# Runs the real tmux-sessionizer package against a real detached tmux server:
# `--list` (the mode fzf re-invokes to render the picker) must offer the home
# entry, each configured ssh host, a repo root itself and the subdirectories of
# a plain root, and flag a running session; `--kill` must end the session
# behind an entry unless the picker runs in it (inside tmux). The fzf picker and prune_stale need an attached terminal,
# so they are not covered. Not an nmt test: nmt renders files but never
# executes a script.
{
  pkgs,
  system,
  mkFixture,
  mkEvalCheck,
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
  spaced = mkFixture {
    configs.home.spaced = {
      inherit system;
      modules = [
        (tier "minimal")
        {
          atelier.features.tmux = {
            enable = true;
            sshSessions = [ "two words" ];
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
  tmux-ssh-alias-contract = mkEvalCheck "tmux-ssh-alias-contract" {
    whitespace-is-rejected =
      !(builtins.tryEval (
        builtins.deepSeq spaced.homeConfigurations.spaced.config.atelier.features.tmux.sshSessions true
      )).success;
  };

  tmux-sessionizer =
    assert sessionizer != null;
    pkgs.runCommand "check-tmux-sessionizer" { nativeBuildInputs = [ pkgs.tmux ]; } ''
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

      # alpha is created last so it is the newest session, the one a
      # clientless `display-message` would wrongly report as current.
      tmux -f /dev/null new-session -d -s other sleep 60
      tmux new-session -d -s alpha -c "$PWD/plain/alpha" sleep 60
      ${sessionizer}/bin/tmux-sessionizer --list > running.txt
      grep -qxF -e "* $PWD/plain/alpha" running.txt \
        || { echo "running session not flagged" >&2; cat running.txt >&2; exit 1; }
      grep -qxF -e "  $PWD/plain/beta" running.txt \
        || { echo "idle entry wrongly flagged" >&2; cat running.txt >&2; exit 1; }

      # Run as if from a pane of the given session, the way tmux sets the
      # environment for run-shell and key bindings.
      kill_from_pane_of() {
        TMUX="$(tmux display-message -p -t "=$1:" '#{socket_path},#{pid},0')" \
          TMUX_PANE="$(tmux display-message -p -t "=$1:" '#{pane_id}')" \
          ${sessionizer}/bin/tmux-sessionizer --kill "* $PWD/plain/alpha"
      }

      # Inside tmux the session the picker runs in is spared.
      kill_from_pane_of alpha
      tmux has-session -t =alpha 2>/dev/null || { echo "--kill ended the current session" >&2; exit 1; }

      # Inside tmux, another session's entry is still killable.
      kill_from_pane_of other
      ! tmux has-session -t =alpha 2>/dev/null || { echo "--kill left the session" >&2; exit 1; }

      # Outside tmux no session is current, newest included.
      tmux new-session -d -s alpha -c "$PWD/plain/alpha" sleep 60
      ${sessionizer}/bin/tmux-sessionizer --kill "* $PWD/plain/alpha"
      ! tmux has-session -t =alpha 2>/dev/null || { echo "--kill spared the newest session outside tmux" >&2; exit 1; }
      tmux kill-server 2>/dev/null || true

      touch $out
    '';
}
