{
  config,
  options,
  pkgs,
  lib,
  user,
  ...
}:
let
  compat = import ../lib/hm-compat.nix { inherit lib options; };
  failures = import ../lib/activation-failures.nix;
in
{
  home.activation = {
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

  # Blocks are written in upstream ssh_config(5) directive names, which is
  # what HM's `programs.ssh.settings` takes.
  programs.ssh = {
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
}
