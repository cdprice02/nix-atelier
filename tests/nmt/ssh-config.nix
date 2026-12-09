# Generated ~/.ssh/config content. This asserts on the final ssh_config(5)
# text, which is what actually matters, rather than on which internal option
# path (hm-compat.nix's sshBlocks) produced it.
#
# UseKeychain is darwin-only (core/ssh.nix gates it on pkgs.stdenv.hostPlatform.isDarwin), so
# `system` decides which assertions apply, the same pattern symlinks.nix
# uses for its own darwin-conditional expected path.
{ system }:
let
  isDarwin = builtins.match ".*-darwin" system != null;
in
{
  ssh-config-renders-identity-and-github-blocks = {
    nmt.description = ''
      core/ssh.nix's programs.ssh: the unmanaged-stub include, the wildcard
      block's IdentityFile/AddKeysToAgent (keyed off user.sshKey, "you" for
      the harness's placeholder identity) and IdentitiesOnly (so every host is
      offered only that key), and github.com's User -- plus UseKeychain on darwin only, the one line hm-compat.nix's
      sshBlocks has to plumb through despite not being a directive-name
      rename at all.
    '';
    nmt.script = ''
      assertFileContains home-files/.ssh/config 'Include ~/.ssh/config.d/*'
      assertFileContains home-files/.ssh/config 'IdentityFile ~/.ssh/you'
      assertFileContains home-files/.ssh/config 'AddKeysToAgent yes'
      assertFileContains home-files/.ssh/config 'Host github.com'
      assertFileContains home-files/.ssh/config 'User git'
      # Scoped to the "Host *" block: github.com's block alone must not
      # satisfy this.
      sed -n '/^Host \*$/,/^Host [^*]/p' "$TESTED/home-files/.ssh/config" \
        | grep -q '^ *IdentitiesOnly yes$' \
        || fail "IdentitiesOnly yes missing from the Host * block"
    ''
    + (
      if isDarwin then
        ''
          assertFileContains home-files/.ssh/config 'UseKeychain yes'
        ''
      else
        ''
          assertFileNotRegex home-files/.ssh/config '^\s*UseKeychain'
        ''
    );
  };
}
