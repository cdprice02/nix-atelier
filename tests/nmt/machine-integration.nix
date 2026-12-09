# Coverage for the user-declared atelier.* activation mechanisms
# (machine.nix, core/ssh.nix): nativeInstallers, configRepos, submodules. All
# three render nothing under the harness's default fixture (empty by
# default -- user-declared, not framework defaults), so this runs against
# its own nmt instance layering in fixtures/machine-integration.nix via
# extraModulePaths, the same real mechanism a private machine module uses.
#
# `system` is needed for the submodule-override assertion below: atelier.
# checkoutPath defaults to a Nix-computed homeDirectory, which
# differs between darwin and Linux, same reason symlinks.nix takes it.
{ system }:
let
  isDarwin = builtins.match ".*-darwin" system != null;
  homeDir = if isDarwin then "/Users/yourusername" else "/home/yourusername";
in
{
  generic-native-installer-renders-for-declared-binary = {
    nmt.description = ''
      atelier.nativeInstallers (machine.nix) goes through the same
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

  config-repo-clone-guarded-on-existing-checkout = {
    nmt.description = ''
      atelier.configRepos (machine.nix): a private repo clone, keyed by the
      path under $HOME to clone into, guarded so a real switch never
      re-clones over local changes.
    '';
    nmt.script = ''
      assertFileContains activate 'Activating %s" "configRepo-repos/private-notes"'
      assertFileContains activate 'if [ ! -d "$HOME/repos/private-notes/.git" ]; then'
      assertFileContains activate 'clone "git@example.com:you/private-notes.git" "$HOME/repos/private-notes"'
    '';
  };

  config-repo-clone-failure-is-recorded-not-fatal = {
    nmt.description = ''
      A failing configRepos clone (no SSH key on GitHub yet) must not abort
      activation: it is the left side of `||` into the shared failure
      record, and BatchMode keeps it from waiting on a prompt.
    '';
    nmt.script = ''
      assertFileContains activate 'ssh -o BatchMode=yes"'
      assertFileContains activate '  - configRepo repos/private-notes clone: ensure your SSH key is added to GitHub, then switch again'
      assertFileContains activate 'warning: configRepo repos/private-notes clone failed'
    '';
  };

  github-host-key-seeded-before-ssh-steps = {
    nmt.description = ''
      github.com's host key is written to known_hosts when absent, and
      is declared before the clone and the private submodule fetch.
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

  submodule-override-wires-private-remote = {
    nmt.description = ''
      atelier.submodules (core/ssh.nix): adds a private remote to the named
      config/ submodule and tracks its work branch, idempotent (skips if
      the private remote already exists). Empty by default under the
      harness's baseline fixture (see the submoduleOverrides marker in
      activation.nix, present but content-free there); this asserts the
      real per-name script once one is actually declared.
    '';
    nmt.script = ''
      assertFileContains activate '_sm_dir="${homeDir}/.nix-atelier/config/claude"'
      assertFileContains activate 'remote add private "git@example.com:you/private-claude.git"'
      assertFileContains activate 'checkout -b work --track private/main'
      assertFileContains activate '  - submodule claude private remote fetch: ensure your SSH key'
    '';
  };

  rustup-toolchains-follow-declared-channels = {
    nmt.description = ''
      atelier.rust (machine.nix) as a consumer sets it: every declared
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
      atelier.tmux.sshSessions (machine.nix): every pane of an ssh session is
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
