# atelier.features.lang-rust as a Config sets it.
# Runs in the nmt instance that layers fixtures/declared-options.nix over the
# Config, which sets the options the default fixture leaves empty.
{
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
}
