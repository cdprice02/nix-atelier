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
  nixProfilePath = ''
    for _p in /nix/var/nix/profiles/default/bin "${config.home.profileDirectory}/bin"; do
      if [ -d "$_p" ]; then
        case ":$PATH:" in
        *":$_p:"*) ;;
        *) PATH="$_p:$PATH" ;;
        esac
      fi
    done
    unset _p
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
  # remote shell is recognisable at a glance on every machine without any
  # per-machine setting; a local terminal is unchanged. `:=` keeps an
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

  # The official Bitwarden CLI. nixpkgs builds it from source; on macOS this
  # wraps Bitwarden's own prebuilt release binary instead, and Linux keeps
  # nixpkgs' build. The `oss` build is the GPL-only one nixpkgs also
  # packages. Bump on darwin: version plus the hash (set it to "" and build;
  # Nix prints the right one).
  # Held at 2026.8.0: 2026.9.x runs a user-key-id backfill on unlock that
  # dies on any API error, including bitwarden.com's 400 "User key id is

  envLocalInit = ''
    if [ -f "$HOME/.config/secrets/env" ]; then
      source "$HOME/.config/secrets/env"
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
        # path on every machine's very first shell startup.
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

    # fish is available alongside zsh/bash; fzf/zoxide fish integration is
    # wired in the shell-tools feature, not here. An interactive fish
    # inherits PATH and secrets from the launching shell, so tools resolve
    #: this repo doesn't set fish as anyone's login shell, so nix-profile
    # sourcing / secrets-env parsing in fish's own dialect isn't wired here
    # (fish can't `source` the POSIX ~/.config/secrets/env directly; zsh/
    # bash always initialize first).
    fish = {
      enable = true;
      interactiveShellInit = caretSshInit.fish;
    };

    # ── Prompt ────────────────────────────────────────────────────────────────
    # caret: zero-subprocess prompt (directory + git branch + exit-status
    # arrow only: no hostname, language versions, AWS region, or command
    # duration; that's caret's own scope boundary, not this config's).
    # Replaces starship, which forks/execs per render and parses a TOML
    # config even for modules that render nothing.
    caret = {
      enable = true;
      truncationLength = 3;
    };

    # ── Editor ────────────────────────────────────────────────────────────────

    vim = {
      enable = true;
      defaultEditor = true;
      settings = {
        number = true;
        relativenumber = true;
        tabstop = 2;
        shiftwidth = 2;
        expandtab = true;
      };
      extraConfig = ''
        syntax on
        set clipboard=unnamed
        set ignorecase
        set smartcase
      '';
    };
  };
}
