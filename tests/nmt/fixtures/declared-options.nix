# Fixture for declared-options.nix's nmt instance: non-default values for the
# options a Config declares itself, which are empty under the harness's default
# fixture, so their activation scripts render something to assert on. It lives
# in the repo tree so the harness can resolve it deterministically, as
# tests/nmt/fixtures/private-identity.nix does.
{
  atelier = {
    nativeInstallers = [
      {
        binary = "examplebin";
        url = "https://example.com/install.sh";
      }
      # A second entry alongside examplebin, to exercise per-entry aliases:
      # only a declared entry's aliases reach the shell (see
      # installer-aliases-only-when-declared below).
      {
        binary = "kiro-cli";
        url = "https://example.com/kiro-install.sh";
        aliases.kiro-cli = "kiro-cli --v3";
      }
    ];
    features = {
      lang-rust = {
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
    };
  };
}
