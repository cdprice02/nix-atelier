# Sole owner of tmux configuration: no other feature may set a tmux option.
# Two features setting conflicting values (e.g. different historyLimit) is a
# hard eval error the instant both are in the same profile; an int option
# can't have two definitions at once. One feature, one value, enforces that
# structurally rather than by convention.
{ mkFeature, lib, ... }:
mkFeature {
  description = "tmux with session persistence and the project sessionizer";
  options.sshSessions = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "denali" ];
    description = "ssh host aliases tmux-sessionizer offers as sessions. Each opens a session of that name running `ssh <host>`, falling back to a local shell when ssh exits; new windows and splits in it run the same command. The hosts also get ssh connection multiplexing. The aliases themselves are resolved by ~/.ssh/config, not defined here.";
  };
  home =
    {
      cfg,
      lib,
      pkgs,
      options,
      ...
    }:
    let
      # Default search roots: where a person's clones live.
      defaultRoots = "$HOME/repos";

      inherit (cfg) sshSessions;
      compat = import ../lib/hm-compat.nix { inherit lib options; };

      # Adapted from ThePrimeagen's session-per-project flow: fuzzy-pick a project directory,
      # then create-or-attach a session named after it. Each entry of the
      # colon-separated TMUX_SESSIONIZER_DIRS is offered directly, along with
      # every submodule it declares, when it is a git repo itself; otherwise its
      # immediate subdirectories are. An explicit directory argument skips the
      # picker. Three entries sit outside that flow: "~ (home)" is the `main`
      # session at $HOME, each atelier.features.tmux.sshSessions host opens a session of
      # that name running ssh, and a typed name that matches nothing becomes a
      # scratch session at $HOME. `--home` jumps straight to `main`. Unlike the
      # original it also manages sessions: running ones are flagged, ctrl-x kills
      # one, and stale restored ones are pruned.
      sessionizer = pkgs.writeShellApplication {
        name = "tmux-sessionizer";
        runtimeInputs = with pkgs; [
          fd
          fzf
          git
          tmux
        ];
        text = ''
          IFS=: read -r -a roots <<< "''${TMUX_SESSIONIZER_DIRS:-${defaultRoots}}"
          ssh_hosts=(${lib.escapeShellArgs sshSessions})
          home_entry="~ (home)"
          ssh_prefix="ssh: "

          # Create the session detached if it is missing, then switch to it.
          # Any further arguments are the session's initial command, which
          # also becomes its default-command: new windows and splits run it too.
          # Re-set on every open because resurrect restores panes but not
          # session options.
          open_session() {
            local name="$1" dir="$2"
            shift 2
            # tmux session names can't contain '.' or ':'.
            name="$(printf '%s' "$name" | tr '.:' '__')"
            if ! tmux has-session -t "=$name" 2>/dev/null; then
              tmux new-session -d -s "$name" -c "$dir" "$@"
            fi
            if [[ $# -gt 0 ]]; then
              tmux set-option -t "=$name:" default-command "$*"
            fi
            if [[ -n "''${TMUX:-}" ]]; then
              tmux switch-client -t "=$name"
            else
              tmux attach-session -t "=$name"
            fi
          }

          if [[ ''${1:-} == --home ]]; then
            open_session main "$HOME"
            exit 0
          fi

          # Project directories on offer, from the current roots.
          project_dirs() {
            local root sm_path
            for root in "''${roots[@]}"; do
              [[ -d "$root" ]] || continue
              if [[ -e "$root/.git" ]]; then
                printf '%s\n' "$root"
                if [[ -f "$root/.gitmodules" ]]; then
                  git config --file "$root/.gitmodules" --get-regexp '\.path$' \
                    | while read -r _ sm_path; do
                      if [[ -d "$root/$sm_path" ]]; then
                        printf '%s\n' "$root/$sm_path"
                      fi
                    done
                fi
              else
                fd --type d --min-depth 1 --max-depth 1 --hidden --exclude .git . "$root"
              fi
            done
          }

          candidates() {
            local host
            printf '%s\n' "$home_entry"
            for host in "''${ssh_hosts[@]}"; do
              printf '%s%s\n' "$ssh_prefix" "$host"
            done
            project_dirs
          }

          # continuum/resurrect bring back every saved session, including ones
          # whose host or repo has since left the config. Kill detached sessions
          # that no current candidate would produce and that are visibly orphaned:
          # their directory is gone, they sit in a $HOME subdirectory (a project
          # that left the roots), or they are a $HOME session running ssh (a
          # removed host). Anything attached, named after a current candidate, or
          # outside $HOME (and still existing) is left alone, as are scratch
          # shells at $HOME. Matching is by name, not path, so a pane that has
          # since cd'd elsewhere does not make a live project session look stale.
          prune_stale() {
            local -A valid=([main]=1)
            local host dir name attached path cmd
            for host in "''${ssh_hosts[@]}"; do
              valid["$(printf '%s' "$host" | tr '.:' '__')"]=1
            done
            while read -r dir; do
              valid["$(basename "$dir" | tr '.:' '__')"]=1
            done < <(project_dirs | sed 's:/$::')
            while IFS=$'\t' read -r name attached path cmd; do
              [[ "$attached" -eq 0 ]] || continue
              [[ -z "''${valid[$name]:-}" ]] || continue
              if [[ ! -d "$path" ]] \
                || [[ "$path" == "$HOME"/* ]] \
                || [[ "$path" == "$HOME" && "$cmd" == ssh ]]; then
                tmux kill-session -t "=$name"
              fi
            done < <(tmux list-sessions -F \
              $'#{session_name}\t#{session_attached}\t#{session_path}\t#{pane_current_command}' \
              2>/dev/null || true)
          }

          # The session an entry opens, by the same naming open_session applies.
          entry_session() {
            case "$1" in
              "$home_entry") printf 'main' ;;
              "$ssh_prefix"*) printf '%s' "''${1#"$ssh_prefix"}" | tr '.:' '__' ;;
              *) basename "$1" | tr '.:' '__' ;;
            esac
          }

          # Picker lines carry a two-character status column in tmux's own
          # window-flag vocabulary: "*" a running session, "-" the previous one
          # (the `prefix L` / switch-client -l target), blank when nothing runs.
          # strip_marker also tolerates fzf trimming the leading blank.
          listing() {
            local -A live=()
            local name last entry mark
            while read -r name; do
              live["$name"]=1
            done < <(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)
            last="$(tmux display-message -p '#{client_last_session}' 2>/dev/null || true)"
            while read -r entry; do
              mark=' '
              name="$(entry_session "$entry")"
              if [[ -n "''${live[$name]:-}" ]]; then mark='*'; fi
              if [[ -n "$last" && "$name" == "$last" ]]; then mark='-'; fi
              printf '%s %s\n' "$mark" "$entry"
            done < <(candidates | sed 's:/$::')
          }
          strip_marker() {
            local line="$1"
            line="''${line#[*-] }"
            printf '%s' "''${line# }"
          }

          # fzf's ctrl-x re-invokes this script for these two: kill the session
          # behind an entry (never the one the picker is running in), and
          # re-list entries so the picker refreshes in place.
          if [[ ''${1:-} == --list ]]; then
            listing
            exit 0
          fi
          if [[ ''${1:-} == --kill ]]; then
            name="$(entry_session "$(strip_marker "$2")")"
            if [[ "$name" != "$(tmux display-message -p '#S' 2>/dev/null || true)" ]]; then
              tmux kill-session -t "=$name" 2>/dev/null || true
            fi
            exit 0
          fi

          if [[ $# -eq 1 ]]; then
            open_session "$(basename "$1")" "$1"
            exit 0
          fi

          prune_stale

          # --print-query puts the typed text on line 1 and the highlighted
          # match, if any, on line 2; fzf exits 1 on no match but still prints.
          { read -r query || true; read -r selected || true; } \
            < <("$0" --list | fzf --prompt 'session> ' --print-query \
              --header '* running  - previous  |  ctrl-x: kill session' \
              --bind "ctrl-x:execute-silent($0 --kill {})+reload($0 --list)" || true)

          selected="$(strip_marker "$selected")"
          if [[ -n "$selected" ]]; then
            case "$selected" in
              "$home_entry") open_session main "$HOME" ;;
              "$ssh_prefix"*)
                host="''${selected#"$ssh_prefix"}"
                # exec $SHELL keeps the window (and the error) after a failed or
                # finished ssh, e.g. when the VPN is down.
                open_session "$host" "$HOME" "ssh $host; exec \$SHELL"
                ;;
              *) open_session "$(basename "$selected")" "$selected" ;;
            esac
          elif [[ -n "$query" ]]; then
            open_session "$query" "$HOME"
          fi
        '';
      };
    in
    {
      home.packages = [ sessionizer ];

      # Every pane of an ssh session is its own connection; multiplexing makes
      # the second and later ones instant and prompt-free. %C is a hash, so the
      # socket path stays under the 104-byte unix socket limit whatever the host
      # name.
      programs.ssh = lib.mkIf (sshSessions != [ ]) (
        compat.sshBlocks {
          ${lib.concatStringsSep " " sshSessions} = {
            ControlMaster = "auto";
            ControlPath = "~/.ssh/cm-%C";
            ControlPersist = "10m";
          };
        }
      );

      programs.tmux = {
        enable = true;
        keyMode = "vi";
        mouse = true;
        # tmux-256color rather than screen-256color: it describes italics and
        # true color correctly, which Neovim's colorschemes and :checkhealth both
        # expect inside tmux.
        terminal = "tmux-256color";
        # Esc reaches Neovim immediately instead of waiting to see whether it
        # starts an Alt-key sequence.
        escapeTime = 0;
        # Lets Neovim notice focus changes (autoread, gitsigns refresh).
        focusEvents = true;
        historyLimit = 50000;
        extraConfig = ''
          # The outer terminal (Windows Terminal, Alacritty) supports 24-bit
          # color; tmux only passes it through if told so.
          set -as terminal-features ",xterm-256color:RGB,alacritty:RGB"
          # Copies in tmux and in Neovim (OSC 52) reach the outer terminal's
          # system clipboard, including the Windows clipboard from WSL.
          set -g set-clipboard on

          set -g status-style bg=black,fg=white
          set -g status-left  "#[fg=green]#S "

          set-window-option -g clock-mode-style 12

          bind | split-window -h
          bind - split-window -v

          # Vim-style copy mode: v starts a selection, y copies it.
          bind -T copy-mode-vi v send-keys -X begin-selection
          bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel

          bind f new-window ${sessionizer}/bin/tmux-sessionizer
          # Back to the `main` session at $HOME, creating it if needed.
          bind h run-shell "${sessionizer}/bin/tmux-sessionizer --home"
          # Claude Code beside the current pane, in the same directory.
          bind C split-window -h -c "#{pane_current_path}" claude
          # lazygit over everything, in the current pane's directory.
          bind g display-popup -E -w 90% -h 90% -d "#{pane_current_path}" lazygit
        '';
        # tmux-continuum wraps tmux-resurrect for automatic save/restore: both
        # are required; continuum alone does not save/restore sessions itself.
        # @continuum-restore is attached to continuum's own plugin entry, not
        # the general extraConfig above: home-manager renders each plugin's own
        # extraConfig immediately before that plugin's run-shell line, but the
        # top-level extraConfig only after every plugin's run-shell line.
        # Continuum reads @continuum-restore itself at run-shell time (in a
        # backgrounded restore check), so setting it from the top-level
        # extraConfig would be a load-order race instead of a guarantee.
        #
        # status-right is set in resurrect's entry, ahead of continuum's
        # run-shell, for the same reason: continuum appends its autosave hook to
        # whatever status-right holds when it loads, so a later `set -g
        # status-right` silently deletes the hook and nothing is ever saved.
        plugins = [
          {
            plugin = pkgs.tmuxPlugins.resurrect;
            extraConfig = ''
              set -g status-right "#[fg=yellow]%I:%M %p %b %-d '%y"
              set -g @resurrect-capture-pane-contents 'on'
              # Added to resurrect's default list (vi, vim, nvim, man, less, ...).
              # A restore on a host whose VPN is down just leaves a shell.
              set -g @resurrect-processes 'ssh'
            '';
          }
          {
            plugin = pkgs.tmuxPlugins.continuum;
            extraConfig = "set -g @continuum-restore 'on'";
          }
        ];
      };
    };
}
