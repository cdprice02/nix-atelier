# Per-shell init contracts: zsh, bash, and fish are deliberately
# *not* configured identically (core/shell.nix and lang-node.nix explain why in
# prose). These pin each asymmetry as an assertion so a change to any of them
# is a deliberate test edit, not a silent drift.
{
  fish-omits-secrets-and-fnm = {
    nmt.description = ''
      fish is never a login shell here (core/shell.nix says so explicitly), so it
      gets neither the POSIX secrets/env source nor fnm's per-shell `eval`.
      Also confirms fish keeps HM's native runtime integration for
      zoxide/fzf/direnv rather than picking up the zsh/bash static-capture
      pattern (mkInit in shell-tools.nix).
    '';
    nmt.script = ''
      assertFileContains  home-files/.config/fish/config.fish 'caret.fish'
      assertFileNotRegex  home-files/.config/fish/config.fish 'secrets/env'
      assertFileNotRegex  home-files/.config/fish/config.fish 'fnm'
      assertFileNotRegex  home-files/.config/fish/config.fish 'hm-shell-init'
    '';
  };

  fish-omits-word-navigation-bindkeys = {
    nmt.description = ''
      The Alt/Home/End bindkeys are zsh-only (bound via bindkey, a zsh
      builtin); fish and bash never had an equivalent added.
    '';
    nmt.script = ''
      assertFileNotRegex home-files/.config/fish/config.fish 'backward-word'
    '';
  };

  zshenv-puts-nix-on-path-first = {
    nmt.description = ''
      envExtra -> .zshenv, sourced before .zshrc, so Nix is on PATH before
      any tool-init hook runs. Load-bearing ordering: nixProfileInit must
      stay in envExtra, not initContent.
    '';
    nmt.script = ''
      assertFileContains home-files/.zshenv 'nix-profile'
      assertFileNotRegex home-files/.zshrc  'nix-profile'
    '';
  };

  nix-profile-bins-added-directly = {
    nmt.description = ''
      nixProfileInit adds the profile bins itself rather than trusting the
      vendor scripts, which return early in a nested login shell. .bashrc
      carries the same prepend ahead of its interactive-only guard, so
      .bashrc sourced before .profile (SUSE) still finds Nix.
    '';
    nmt.script = ''
      for f in .zshenv .profile .bashrc; do
        assertFileContains home-files/$f '_nix_first=/nix/var/nix/profiles/default/bin'
        assertFileContains home-files/$f '*) PATH="$_p''${PATH:+:$PATH}" ;;'
      done
      prepend=$(grep -n '_nix_first=/nix/var/nix/profiles/default/bin' "$TESTED/home-files/.bashrc" | head -1 | cut -d: -f1)
      guard=$(grep -n 'interactive shells' "$TESTED/home-files/.bashrc" | head -1 | cut -d: -f1)
      if [ -z "$prepend" ] || [ -z "$guard" ] || [ "$prepend" -ge "$guard" ]; then
        fail ".bashrc: PATH prepend (line $prepend) must precede the interactive guard (line $guard)"
      fi
    '';
  };

  nix-default-profile-dropped-once-system-nix-exists =
    { pkgs, ... }:
    let
      # nmt's pkgs is scrubbed; the shells and Nix's vendor script need to be
      # real, and the script is the one Nix itself ships.
      real = import pkgs.path { inherit (pkgs.stdenv.hostPlatform) system; };
    in
    {
      nmt.description = ''
        The installer's default profile (newer Nix than the one the daemon
        runs once nix-darwin or NixOS has a system profile) must not outrank
        the system profile: the vendor nix-daemon.sh prepends it itself, so
        the rendered snippet has to strip it afterwards. Runs the snippet
        after Nix's real nix-daemon.sh under sh, bash and zsh, with and
        without a system nix, and asserts the exact resulting PATH; then
        every position the stripped entry can take.
      '';
      nmt.script = ''
        for f in .zshenv .profile .bashrc; do
          assertFileContains home-files/$f '[ -e /run/current-system/sw/bin/nix ]'
        done

        sandbox=$(mktemp -d)
        mkdir -p "$sandbox/sys" "$sandbox/default" "$sandbox/home"
        def=$sandbox/default
        sys=$sandbox/sys
        sed -e "s#/nix/var/nix/profiles/default/bin#$def#g" \
          ${real.nix}/etc/profile.d/nix-daemon.sh > "$sandbox/daemon.sh"
        sed -n '/^_nix_first=/,/^export PATH/p' "$TESTED/home-files/.bashrc" \
          | sed -e "s#/run/current-system/sw/bin#$sys#g" \
                -e "s#/nix/var/nix/profiles/default/bin#$def#g" \
          > "$sandbox/snippet.sh"
        [ -s "$sandbox/snippet.sh" ] || fail "could not extract the PATH snippet from .bashrc"

        expect() {
          if [ "$2" != "$3" ]; then
            fail "$1: expected PATH '$3', got '$2'"
          fi
        }

        for sh in "${real.dash}/bin/dash" "${real.bash}/bin/bash" "${real.zsh}/bin/zsh -f"; do
          rm -f "$sys/nix"
          got=$(env -i HOME="$sandbox/home" PATH=/usr/bin:/bin $sh -c \
            ". $sandbox/daemon.sh; . $sandbox/snippet.sh; echo \"\$PATH\"")
          expect "$sh without system nix" "$got" "$sandbox/home/.nix-profile/bin:$def:/usr/bin:/bin"

          touch "$sys/nix"
          got=$(env -i HOME="$sandbox/home" PATH=/usr/bin:/bin $sh -c \
            ". $sandbox/daemon.sh; . $sandbox/snippet.sh; echo \"\$PATH\"")
          expect "$sh with system nix" "$got" "$sys:$sandbox/home/.nix-profile/bin:/usr/bin:/bin"

          while IFS='|' read -r label input want; do
            got=$(env -i HOME="$sandbox/home" PATH="$input" $sh -c ". $sandbox/snippet.sh; echo \"\$PATH\"")
            expect "$sh strip ($label)" "$got" "$want"
          done <<CASES
        only|$def|$sys
        first|$def:/a:/b|$sys:/a:/b
        middle|/a:$def:/b|$sys:/a:/b
        last|/a:/b:$def|$sys:/a:/b
        repeated|$def:/a:$def:/b:$def|$sys:/a:/b
        empty entry kept|/a::/b:$def|$sys:/a::/b
        system bin already present|/a:$sys:$def|/a:$sys
        CASES
        done
      '';
    };

  zsh-compinit-cache-fires = {
    nmt.description = ''
      Regression guard: this cache was once committed in a state where it
      silently never fired (caught only by reading generated output).
    '';
    nmt.script = ''
      assertFileContains home-files/.zshrc 'compinit -C'
      assertFileContains home-files/.zshrc 'zcompdump'
    '';
  };

  zsh-has-secrets-fnm-and-bindkeys = {
    nmt.description = ''
      The positive side of the fish asymmetries above: zsh (a real login
      shell here) gets secrets/env, fnm, and the word-navigation bindkeys.
    '';
    nmt.script = ''
      assertFileContains home-files/.zshrc 'secrets/env'
      assertFileContains home-files/.zshrc 'fnm env --use-on-cd'
      assertFileContains home-files/.zshrc 'backward-word'
    '';
  };

  bash-has-secrets-and-fnm-but-no-bindkeys = {
    nmt.description = ''
      bash gets the same secrets/env + fnm treatment as zsh (it can also be
      a login shell here), but never had the zsh-specific bindkeys added.
    '';
    nmt.script = ''
      assertFileContains home-files/.bashrc 'secrets/env'
      assertFileContains home-files/.bashrc 'fnm env --use-on-cd'
      assertFileNotRegex home-files/.bashrc 'backward-word'
    '';
  };

  no-installer-aliases-by-default = {
    nmt.description = ''
      Under this instance's default fixture only claude is a native
      installer and it declares no aliases, so the framework adds no vendor
      alias to the shell. See declared/native-installers.nix's
      installer-aliases-only-when-declared for the positive case.
    '';
    nmt.script = ''
      assertFileNotRegex home-files/.zshrc 'kiro-cli'
      assertFileNotRegex home-files/.bashrc 'kiro-cli'
    '';
  };

  static-tool-init-captures-are-sourced = {
    nmt.description = ''
      zsh/bash source a build-time capture of `zoxide/fzf/direnv init`
      (mkInit in shell-tools.nix) instead of running it on every shell
      startup. Asserting the "hm-shell-init-*" derivation name in the
      rendered file (rather than the underlying `... init zsh` text, which
      would also match a live eval) is what actually distinguishes the
      static capture from the eval it replaced.
    '';
    nmt.script = ''
      assertFileContains home-files/.zshrc 'hm-shell-init-zoxide-zsh'
      assertFileContains home-files/.zshrc 'hm-shell-init-direnv-zsh'
      assertFileContains home-files/.zshrc 'hm-shell-init-fzf-zsh'

      assertFileContains home-files/.bashrc 'hm-shell-init-zoxide-bash'
      assertFileContains home-files/.bashrc 'hm-shell-init-direnv-bash'
      assertFileContains home-files/.bashrc 'hm-shell-init-fzf-bash'
    '';
  };

  fzf-zsh-has-zle-guard = {
    nmt.description = ''
      fzf's zsh init toggles the `zle` option, which warns
      ("can't change option: zle") in interactive-but-non-zle contexts.
      zsh guards the source behind an `if [[ $options[zle] = on ]]`; bash
      has no such option and must not carry the guard.
    '';
    nmt.script = ''
      assertFileContains home-files/.zshrc  'options[zle]'
      assertFileNotRegex home-files/.bashrc 'options\[zle\]'
    '';
  };

  caret-ssh-color-precedes-caret = {
    nmt.description = ''
      Every shell sets the SSH directory color, and sets it before sourcing
      caret: caret reads CARET_COLOR_DIR once, at source time, so the other
      order would silently never take effect.
    '';
    nmt.script = ''
      for f in .zshrc .bashrc .config/fish/config.fish; do
        file=$TESTED/home-files/$f
        assertFileContains "home-files/$f" 'SSH_CONNECTION'
        ssh=$(grep -n 'SSH_CONNECTION' "$file" | head -1 | cut -d: -f1)
        caret=$(grep -n 'share/caret/caret\.' "$file" | head -1 | cut -d: -f1)
        if [ -z "$caret" ] || [ "$ssh" -ge "$caret" ]; then
          fail "$f: SSH color (line $ssh) must precede caret's source (line $caret)"
        fi
      done
    '';
  };
}
