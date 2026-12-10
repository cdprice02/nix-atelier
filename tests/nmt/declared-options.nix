# Coverage for the user-declared atelier.* activation mechanisms
# (native-installers.nix, rust, tmux): nativeInstallers, rust, tmux.sshSessions. These
# render nothing extra under the harness's default fixture (user-declared,
# not framework defaults), so this runs against its own nmt instance layering
# in fixtures/declared-options.nix as one of the Config's modules, the same real
# mechanism a private machine module uses.
{
  generic-native-installer-renders-for-declared-binary = {
    nmt.description = ''
      atelier.nativeInstallers (native-installers.nix) goes through the same
      mkNativeInstaller as claude.nix's own entry, keyed by binary name.
      Confirms a user-declared entry actually renders, not just the one
      entry the framework ships itself.
    '';
    nmt.script = ''
      assertFileContains activate 'Activating %s" "nativeInstaller-examplebin"'
      assertFileContains activate 'if [ -z "$DRY_RUN_CMD" ] && [ ! -x "$HOME/.local/bin/examplebin" ]; then'
      assertFileContains activate 'installing examplebin via its native installer'
      assertFileContains activate 'curl -fsSL https://example.com/install.sh'
      assertFileContains activate '  - examplebin native installer: switch again to retry'
    '';
  };

  github-host-key-seeded-before-ssh-steps = {
    nmt.description = ''
      github.com's host key is written to known_hosts when absent, and
      is declared before any step that reaches GitHub over ssh.
    '';
    nmt.script = ''
      assertFileContains activate 'ssh-keygen -F github.com'
      assertFileContains activate 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl'
    '';
  };

  installer-aliases-only-when-declared = {
    nmt.description = ''
      A nativeInstallers entry's aliases reach zsh and bash. The fixture's
      kiro-cli entry declares one; the examplebin entry declares none, so
      it adds none. See shell-init.nix's no-installer-aliases-by-default for
      the default fixture, where no entry exists at all.
    '';
    nmt.script = ''
      assertFileRegex home-files/.zshrc 'kiro-cli=.*kiro-cli --v3'
      assertFileRegex home-files/.bashrc 'kiro-cli=.*kiro-cli --v3'
      assertFileNotRegex home-files/.zshrc 'examplebin='
    '';
  };

  claude-is-a-native-installer-entry = {
    nmt.description = ''
      claude is one nativeInstallers entry: its installer is keyed by
      binary name, like any declared entry.
    '';
    nmt.script = ''
      assertFileContains activate 'Activating %s" "nativeInstaller-claude"'
      assertFileContains activate '"$HOME/.local/bin/claude" ]'
    '';
  };

  rustup-toolchains-follow-declared-channels = {
    nmt.description = ''
      atelier.features.lang-rust as a consumer sets it: every declared
      channel is installed when missing, and `rustup default` follows
      defaultToolchain rather than stable.
    '';
    nmt.script = ''
      assertFileContains activate 'for _tc in "stable" "beta" "nightly"; do'
      assertFileContains activate '_rustup default "nightly" >/dev/null'
    '';
  };

  ssh-sessions-get-connection-multiplexing = {
    nmt.description = ''
      atelier.features.tmux.sshSessions: every pane of an ssh session is
      its own connection (the sessionizer sets the session's default-command),
      so the same hosts get one multiplexed ssh_config block rather than a
      login per pane. The sessionizer entries themselves are asserted in
      tmux.nix's tests against the fixture.
    '';
    nmt.script = ''
      assertFileContains home-files/.ssh/config 'Host hosta hostb'
      assertFileContains home-files/.ssh/config 'ControlMaster auto'
      assertFileContains home-files/.ssh/config 'ControlPath ~/.ssh/cm-%C'
      assertFileContains home-files/.ssh/config 'ControlPersist 10m'
    '';
  };
}
