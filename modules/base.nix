{
  config,
  options,
  pkgs,
  lib,
  user,
  ...
}:
let
  # Names the Home Manager options that master renamed in one place. See
  # modules/lib/hm-compat.nix.
  compat = import ./lib/hm-compat.nix { inherit lib options; };
  failures = import ./lib/activation-failures.nix;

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
  # already set" when another client recorded it first. Retest on bump.
  bitwarden-cli =
    if pkgs.stdenv.hostPlatform.isDarwin then
      let
        version = "2026.8.0";
        asset = {
          name = "bw-oss-macos-arm64";
          hash = "sha256-QVkZqT+St5Bms5MPtywPbK4nn1QT7RRf3IPYCch+q2I=";
        };
      in
      pkgs.stdenvNoCC.mkDerivation {
        pname = "bitwarden-cli";
        inherit version;
        src = pkgs.fetchzip {
          url = "https://github.com/bitwarden/clients/releases/download/cli-v${version}/${asset.name}-${version}.zip";
          inherit (asset) hash;
          stripRoot = false;
        };
        # A single-executable bundle: stripping or patching it breaks the
        # payload appended to the binary.
        dontFixup = true;
        installPhase = "install -Dm755 bw $out/bin/bw";
        meta = {
          description = "Official Bitwarden CLI (prebuilt release binary)";
          homepage = "https://github.com/bitwarden/clients";
          license = lib.licenses.gpl3Only;
          sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
          platforms = [ "aarch64-darwin" ];
          mainProgram = "bw";
        };
      }
    else
      pkgs.bitwarden-cli;

  envLocalInit = ''
    if [ -f "$HOME/.config/secrets/env" ]; then
      source "$HOME/.config/secrets/env"
    fi
  '';

  # Commits use the GitHub noreply address so the real email never enters
  # public commit history: this repo, and any fork of it, is public.
  # GitHub attributes commits from either noreply form to the account, so
  # this costs nothing and is strictly better than a real address by default.
  # Falls back to user.email when the identity has no github block at all
  # (e.g. the nmt test fixture). user.email itself stays required regardless:
  # it's still where sshKey is derived from (see flake.nix).
  gitEmail =
    if !(user ? github) then
      user.email
    else if user.github ? id then
      "${toString user.github.id}+${user.github.user}@users.noreply.github.com"
    else
      "${user.github.user}@users.noreply.github.com";
in
{
  home = {
    inherit (user) username;
    # mkForce overrides HM's default homeDirectory derivation, which is unreliable
    # on WSL2 and non-standard Linux setups where /home may not match expectations.
    homeDirectory = lib.mkForce (
      if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${user.username}" else "/home/${user.username}"
    );

    # Runtime-tool PATH and writable install prefixes (cargo/npm/uv/bun/pixi)
    # live in modules/env.nix, imported alongside this module for every profile.

    packages = with pkgs; [
      # Home Manager: needed for setup across all profiles and devices
      pkgs.home-manager

      # just: task runner / discoverability layer (`just --list` shows all commands)
      # nh: what `just switch` calls (see justfile) instead of raw
      # darwin-rebuild/home-manager -- needs to be on every profile's PATH
      # before the first nh-based switch runs, same bootstrap requirement as
      # just itself, so it lives here rather than in a feature that could be
      # excluded.
      just
      nh

      # base is what any machine wants; shell-tools is the interactive
      # comfort layer. These have genuine bootstrap/scripting/ops value
      # independent of an interactive session -- a headless `minimal`
      # machine wants them exactly as much as a daily driver does. The
      # nicer-but-optional layer (ripgrep/fd/bat/eza/lazygit/btop/
      # fastfetch, zoxide/fzf/direnv) lives in the shell-tools feature
      # instead, which `minimal` doesn't pull in.
      jq
      # The Go yq (mikefarah), not the Python jq wrapper: `yq '.a.b' file`
      # reads yaml, json and toml alike, so scripts and agents have one
      # structured-data parser to reach for beside jq.
      yq-go
      git-lfs
      wget
      rsync
      tree
      ncdu
      htop

      # Secrets: sops/age for the opt-in sops-nix secrets management
      # (modules/secrets-sops.nix; the age private key itself is placed
      # manually, not retrieved automatically: see that module's own
      # comment for why). bitwarden-cli is independent of sops: a general
      # password-manager CLI, not part of the sops key-retrieval path. It has
      # no agent: `export BW_SESSION="$(bw unlock --raw)"` per shell.
      sops
      age
      bitwarden-cli
    ];

    activation = {
      # entryAfter writeBoundary: ~/.ssh must exist (written by HM) before ssh-keygen runs.
      # A failed ssh-keygen is recorded rather than aborting the switch:
      # nothing later in activation depends on the key, and Nix's ssh-keygen
      # can't resolve users that come from the host's NSS (LDAP, sssd), since
      # Nix's glibc never loads the host's NSS modules.
      sshKey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ ! -f "$HOME/.ssh/${user.sshKey}" ]; then
          $DRY_RUN_CMD mkdir -p "$HOME/.ssh"
          $DRY_RUN_CMD chmod 700 "$HOME/.ssh"
          if $DRY_RUN_CMD ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -C "${user.email}" \
            -f "$HOME/.ssh/${user.sshKey}" -N ""; then
            echo "SSH key generated: ~/.ssh/${user.sshKey}"
            echo "Add to GitHub: https://github.com/settings/keys"
            cat "$HOME/.ssh/${user.sshKey}.pub"
          else
            ${failures.record {
              step = "ssh-keygen for ~/.ssh/${user.sshKey}";
              detail = "create the key yourself or symlink an existing one there, then switch again";
            }}
          fi
        fi
      '';

      # Pins github.com's published ed25519 host key so the first SSH clone
      # (configRepos) and the private submodule fetch never stop at the
      # host-key prompt on a machine that has never contacted GitHub. Pinned
      # rather than keyscanned: a scan needs the network and trusts whatever
      # answers. Skipped when any github.com entry exists, so a rotated key
      # in the user's own known_hosts is never overridden.
      githubKnownHost = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ -z "$DRY_RUN_CMD" ] && ! ${pkgs.openssh}/bin/ssh-keygen -F github.com -f "$HOME/.ssh/known_hosts" >/dev/null 2>&1; then
          if mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh" \
            && echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> "$HOME/.ssh/known_hosts"; then
            echo "github.com added to ~/.ssh/known_hosts"
          else
            ${failures.record {
              step = "github.com host key in ~/.ssh/known_hosts";
              detail = "add it yourself (ssh-keyscan github.com), then switch again";
            }}
          fi
        fi
      '';

      # For each entry in atelier.submodules, wire up a private remote
      # in the corresponding config/ submodule and check out a tracking
      # branch. Idempotent: skips if the remote already exists.
      # entryAfter writeBoundary: submodule dirs must be cloned before we can add remotes.
      # atelier.submodules = { claude = "git@github.com:you/private-claude.git"; };
      submoduleOverrides = lib.hm.dag.entryAfter [ "writeBoundary" "githubKnownHost" ] (
        let
          inherit (config.atelier) submodules checkoutPath;
          git = "${pkgs.git}/bin/git";
          mkOverride = name: url: ''
            _sm_dir="${checkoutPath}/config/${name}"
            if [ -e "$_sm_dir/.git" ]; then
              _has_private=$(${git} -C "$_sm_dir" remote get-url private 2>/dev/null && echo yes || echo no)
              if [ "$_has_private" = "no" ]; then
                $DRY_RUN_CMD ${git} -C "$_sm_dir" remote add private "${url}"
                if GIT_SSH="${pkgs.openssh}/bin/ssh" $DRY_RUN_CMD ${git} -C "$_sm_dir" fetch private; then
                  $DRY_RUN_CMD ${git} -C "$_sm_dir" checkout -b work --track private/main \
                    || ${git} -C "$_sm_dir" checkout work
                  echo "submodule ${name}: private remote configured (${url})"
                else
                  $DRY_RUN_CMD ${git} -C "$_sm_dir" remote remove private
                  ${failures.record {
                    step = "submodule ${name} private remote fetch";
                    detail = "ensure your SSH key is added to GitHub, then switch again";
                  }}
                fi
              fi
            fi
          '';
        in
        lib.concatStrings (lib.mapAttrsToList mkOverride submodules)
      );
    };

    # stateVersion gates Home Manager's migration behavior (default file
    # locations/formats), not a version pin: bumping it can require manual
    # data migration on a machine that has already applied an older value.
    # Before switching on an existing machine, diff `home-manager news`
    # output and check for anything relevant to programs enabled here (git,
    # zsh, tmux, vim, ssh).
    stateVersion = "25.05";
  };

  atelier.doctor.checkoutLinks.gitalias = "${config.atelier.checkoutPath}/config/git/gitalias/gitalias.txt";

  # lib.mkMerge, not `//`: the compat helpers below return *nested* fragments
  # (programs.git.settings.user, programs.git.delta) that overlap each other's
  # parent attributes. `//` is a shallow merge, so it would silently drop the
  # losing side of any such overlap rather than combining them. mkMerge defers
  # to the module system's own recursive merge, which also keeps mkForce
  # priorities working (a private extraModulePaths module can override this
  # identity that way, via hm-compat's gitIdentity `force` option).
  programs = lib.mkMerge [
    {
      # ── Shells ────────────────────────────────────────────────────────────────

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

      # ── SSH ───────────────────────────────────────────────────────────────────
      # credential.helper is NOT set here: gui-darwin/gui-linux own that

      # Blocks are written in upstream ssh_config(5) directive names, which is
      # what HM's `programs.ssh.settings` takes.
      ssh = {
        enable = true;
        includes = [ "~/.ssh/config.d/*" ]; # unmanaged: machine-specific stubs live here, hand-written or dropped by an extraModulePaths module
      }
      // compat.sshBlocks (
        {
          "*" = {
            IdentityFile = "~/.ssh/${user.sshKey}";
            AddKeysToAgent = "yes";
            # Without this ssh offers every agent key to every host, which
            # trips MaxAuthTries on servers that count each offered key.
            IdentitiesOnly = true;
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            UseKeychain = "yes";
          };
          "github.com" = {
            User = "git";
          };
        }
        # Every pane of an ssh session is its own connection (see tmux.nix);
        # multiplexing makes the second and later ones instant and
        # prompt-free. %C is a hash, so the socket path stays under the
        # 104-byte unix socket limit whatever the host name.
        // lib.optionalAttrs (config.atelier.tmux.sshSessions != [ ]) {
          ${lib.concatStringsSep " " config.atelier.tmux.sshSessions} = {
            ControlMaster = "auto";
            ControlPath = "~/.ssh/cm-%C";
            ControlPersist = "10m";
          };
        }
      )
      // compat.sshDefaultConfigOff;

      # ── Git ───────────────────────────────────────────────────────────────────

      git = lib.mkMerge [
        {
          enable = true;

          includes = [
            # self doesn't include submodule contents in the Nix store; use live
            # path instead. Just a string here, never dereferenced by Nix itself
            # (only by git, later, at its own runtime), so this needs no
            # impurity at eval time regardless -- unlike extraModulePaths, which
            # really does import an out-of-store path (see modules/machine.nix).
            { path = "${config.atelier.checkoutPath}/config/git/gitalias/gitalias.txt"; }
          ];

          ignores = [
            ".DS_Store"
            ".AppleDouble"
            ".LSOverride"
            ".env"
            ".env.local"
            "*.env"
            ".env.*"
            ".config/secrets/"
            "*.pyc"
            "__pycache__/"
            ".venv/"
            ".ipynb_checkpoints/"
            ".direnv/"
            "node_modules/"
            ".idea/"
            ".vscode/"
            "*.swp"
            "*.swo"
            "target/"
          ];
        }
        (compat.gitIdentity {
          inherit (user) name;
          email = gitEmail;
        })
        (compat.gitConfig {
          init.defaultBranch = "main";
          pull.rebase = false;
          push.default = "simple";
          push.autoSetupRemote = true;
          core.autocrlf = "input";
          # diff.tool and merge.tool are set by gui-darwin/gui-linux (where `code` is available)
          # credential.helper intentionally absent: set by gui-darwin or gui-linux
        })
      ];
    }
    # delta's `enable` pulls in the delta package itself (see the home.packages
    # comment above) and wires it in as git's actual diff pager. Which option
    # path that lives under moved in HM master: hm-compat picks the right one,
    # and on the pinned pair it lands under programs.git, which is exactly why
    # this is a mkMerge element rather than a `//` operand.
    (compat.deltaConfig {
      navigate = true;
      line-numbers = true;
    })
  ];
}
