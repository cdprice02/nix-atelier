# Sole owner of tmux configuration: no other feature may set a tmux option.
# Two features setting conflicting values (e.g. different historyLimit) is a
# hard eval error the instant both are in the same Config; an int option
# can't have two definitions at once. One feature, one value, enforces that
# structurally rather than by convention.
{ mkFeature, lib, ... }:
mkFeature {
  description = "tmux with session persistence and the project sessionizer";
  options.sshSessions = lib.mkOption {
    type = lib.types.listOf (lib.types.strMatching "[^[:space:]]+");
    default = [ ];
    example = [ "denali" ];
    description = "ssh host aliases tmux-sessionizer offers as sessions. Each opens a session of that name running `ssh <host>`, falling back to a local shell when ssh exits; new windows and splits in it run the same command. The hosts also get ssh connection multiplexing. The aliases themselves are resolved by ~/.ssh/config, not defined here, and must not contain whitespace.";
  };
  home =
    {
      cfg,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (cfg) sshSessions;

      sessionizer = pkgs.writeShellApplication {
        name = "tmux-sessionizer";
        runtimeInputs = with pkgs; [
          fd
          fzf
          tmux
        ];
        runtimeEnv.TMUX_SESSIONIZER_SSH_HOSTS = lib.concatStringsSep " " sshSessions;
        text = builtins.readFile ./tmux/sessionizer.sh;
      };
    in
    {
      home.packages = [ sessionizer ];

      # Every pane of an ssh session is its own connection; multiplexing makes
      # the second and later ones instant and prompt-free. %C is a hash, so the
      # socket path stays under the 104-byte unix socket limit whatever the host
      # name.
      programs.ssh = lib.mkIf (sshSessions != [ ]) {
        settings.${lib.concatStringsSep " " sshSessions} = {
          ControlMaster = "auto";
          ControlPath = "~/.ssh/cm-%C";
          ControlPersist = "10m";
        };
      };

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
