# Fixture for machine-integration.nix's nmt instance: sets non-default
# values for every atelier.* option machine.nix/base.nix own, so their
# activation scripts (empty/absent under the harness's default fixture,
# since these are user-declared and default to empty) actually render
# something to assert on. Lives inside the repo's own tree for the same
# reason tests/nmt/fixtures/private-identity.nix does: a fixture has to be
# something the harness can resolve deterministically.
{
  atelier = {
    nativeInstallers = [
      {
        binary = "examplebin";
        url = "https://example.com/install.sh";
      }
      # A second entry alongside examplebin: kiro-cli is the one native
      # binary that once got a shell alias, so it stays here to prove
      # declaring it adds none (see kiro-cli-is-not-aliased).
      {
        binary = "kiro-cli";
        url = "https://example.com/kiro-install.sh";
      }
    ];
    configRepos = {
      "repos/private-notes" = "git@example.com:you/private-notes.git";
    };
    rust = {
      toolchains = [
        "stable"
        "beta"
        "nightly"
      ];
      defaultToolchain = "nightly";
    };
    tmux.sshSessions = [
      "hosta"
      "hostb"
    ];
    submodules = {
      claude = "git@example.com:you/private-claude.git";
    };
  };
}
