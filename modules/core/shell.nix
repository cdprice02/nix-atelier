{
  config,
  lib,
  ...
}:
let
  # The vendor scripts can't be relied on to put Nix on PATH: nix-daemon.sh
  # returns early on the exported __ETC_PROFILE_NIX_SOURCED, so a nested
  # login shell (a tmux pane) under an /etc/profile that assigns PATH
  # (Debian) gets nothing back, and after a switch the user profile need not
  # contain Nix's own etc/profile.d at all. So the profile bins are added
  # directly, idempotently, with the user profile ahead of the default one.
  #
  # The default profile holds the installer's Nix, which is newer than the
  # one nix-darwin (and NixOS) puts in the system profile and runs in the
  # daemon and GC jobs. A client newer than its daemon is a version clash, so
  # once the system profile has a nix it supplies the client: the default
  # profile is stripped from PATH, not merely left unadded, because the
  # vendor nix-daemon.sh prepends it itself. That script is still sourced
  # for the variables it exports (certificates, XDG_DATA_DIRS), and its own
  # once-per-shell guard keeps a later /etc rc file from re-adding the
  # profile. Before the first switch the default profile is the only Nix.
  nixProfilePath = ''
    _nix_first=/nix/var/nix/profiles/default/bin
    if [ -e /run/current-system/sw/bin/nix ]; then
      _nix_first=/run/current-system/sw/bin
      _nix_new=
      _nix_sep=
      _nix_old="$PATH:"
      while [ -n "$_nix_old" ]; do
        _p=''${_nix_old%%:*}
        _nix_old=''${_nix_old#*:}
        if [ "$_p" != /nix/var/nix/profiles/default/bin ]; then
          _nix_new="$_nix_new$_nix_sep$_p"
          _nix_sep=:
        fi
      done
      PATH=$_nix_new
      unset _nix_new _nix_sep _nix_old
    fi
    for _p in "$_nix_first" "${config.home.profileDirectory}/bin"; do
      if [ -d "$_p" ]; then
        case ":$PATH:" in
        *":$_p:"*) ;;
        *) PATH="$_p''${PATH:+:$PATH}" ;;
        esac
      fi
    done
    unset _p _nix_first
    export PATH
  '';

  # Both paths are tried: single-user Nix (common on WSL2/macOS standalone) sources
  # ~/.nix-profile/...; multi-user Nix daemon sources /nix/var/nix/profiles/...
  # Only the installed variant will exist; the other source is a no-op.
  nixProfileInit = ''
    # Single-user Nix
    if [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then
      . "$HOME/.nix-profile/etc/profile.d/nix.sh"
    fi
    # Multi-user Nix daemon
    if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
      . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
    fi
  ''
  + nixProfilePath;

  # caret takes its colors from CARET_* at source time and, by design, shows
  # no hostname. Over SSH the directory turns magenta instead of blue, so a
  # remote shell is recognisable at a glance on every Host without any
  # per-Host setting; a local terminal is unchanged. `:=` keeps an
  # explicit CARET_COLOR_DIR winning. Each must run before caret's own
  # source, which caret's module adds with mkAfter: these sit at the default
  # priority, so they do. bash takes an ANSI code, zsh and fish a name.
  caretSshInit = {
    bash = ''
      if [ -n "''${SSH_CONNECTION:-}" ]; then
        : "''${CARET_COLOR_DIR:=35}"
      fi
    '';
    zsh = ''
      if [[ -n ''${SSH_CONNECTION:-} ]]; then
        : "''${CARET_COLOR_DIR:=magenta}"
      fi
    '';
    fish = ''
      if set -q SSH_CONNECTION; and not set -q CARET_COLOR_DIR
        set -g CARET_COLOR_DIR magenta
      end
    '';
  };

  envLocalInit = ''
    if [ -f "$HOME/${config.atelier.features.secrets.envFile}" ]; then
      source "$HOME/${config.atelier.features.secrets.envFile}"
    fi
  '';
in
{
  programs = {
    zsh = {
      enable = true;
      enableCompletion = true;
      # Rebuild the completion dump (which audits every fpath dir: the
      # dominant zsh-startup cost) at most once a day; otherwise reuse the
      # cached dump and skip the audit with -C. This is the big startup win.
      completionInit = ''
        autoload -Uz compinit
        # Full compinit (rebuild the dump + audit every fpath dir) when the
        # cached dump is missing OR older than a day; otherwise load it and
        # skip the audit (-C). The glob alone only catches "exists and
        # stale": an (N…) qualifier against a nonexistent file matches
        # nothing, which would otherwise silently take the fast, unaudited
        # path on every Host's very first shell startup.
        _zdumpfile="''${ZDOTDIR:-$HOME}/.zcompdump"
        _zdump=($_zdumpfile(N.mh+24))
        if [[ ! -f $_zdumpfile ]] || (( $#_zdump )); then
          compinit
        else
          compinit -C
        fi
        unset _zdumpfile _zdump
      '';
      # envExtra → .zshenv (sourced first, before .zshrc). Nix must be on
      # PATH before any other module's tool-integration init hooks run.
      envExtra = nixProfileInit;
      initContent =
        envLocalInit
        + caretSshInit.zsh
        + ''
          # Word navigation: Alt/Option+arrow. Alacritty with option_as_alt sends
          # xterm-style sequences on macOS; Linux terminals send the same sequences.
          bindkey '^[[1;3D' backward-word
          bindkey '^[[1;3C' forward-word
          # Home/End keys (also covers Cmd+Left/Right via Alacritty keybindings.toml)
          bindkey '^[[H' beginning-of-line
          bindkey '^[[F' end-of-line
        '';
    };

    bash = {
      enable = true;
      enableCompletion = true;
      profileExtra = nixProfileInit;
      # Some distros' /etc/profile (SUSE) source ~/.bashrc before bash reads
      # ~/.bash_profile, so .bashrc's first pass would otherwise run before
      # .profile has put Nix on PATH.
      bashrcExtra = lib.mkBefore nixProfilePath;
      initExtra = envLocalInit + caretSshInit.bash;
    };

    # fish is never a login shell here: an interactive fish inherits PATH and
    # secrets from the zsh or bash that launched it, since it cannot source
    # the POSIX secrets env file. Its fzf and zoxide integration lives in the
    # shell-tools feature.
    fish = {
      enable = true;
      interactiveShellInit = caretSshInit.fish;
    };

    # caret: zero-subprocess prompt (directory, git branch and exit-status
    # arrow only; hostname, language versions and command duration are out of
    # its scope).
    caret = {
      enable = true;
      truncationLength = 3;
    };
  };
}
