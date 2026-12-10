{ mkFeature, lib, ... }:
mkFeature {
  description = "rustup toolchains and the cargo tools";
  options = {
    toolchains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "stable" ];
      example = [
        "stable"
        "beta"
        "nightly"
      ];
      description = "rustup toolchains lang-rust installs at activation when missing. Never updated on switch: `rustup update` does that. A project's `rust-toolchain.toml` still wins inside that project.";
    };
    defaultToolchain = lib.mkOption {
      type = lib.types.str;
      default = "stable";
      description = "Toolchain `rustup default` points at, used outside any project that pins its own. Must be one of toolchains.";
    };
  };
  home =
    {
      cfg,
      lib,
      pkgs,
      user,
      atelierLib,
      ...
    }:
    let
      inherit (cfg) toolchains defaultToolchain;
      rustupBin = "${pkgs.rustup}/bin/rustup";
      host = pkgs.stdenv.hostPlatform.rust.rustcTarget;
      components = [
        "clippy"
        "rustfmt"
        "rust-src"
        "rust-analyzer"
      ];

      # Outranks rustup's own rust-analyzer proxy, which resolves through the
      # project's pinned toolchain and fails when that pin omits the component.
      # This one always runs the default toolchain's analyzer, which reads std
      # from whichever toolchain the project uses. Exec'd by path, not via
      # `rustup run`: that exports RUSTUP_TOOLCHAIN, which would override the
      # project's pin for every cargo and rustc the analyzer spawns. nixpkgs'
      # rust-analyzer is not used: it is versioned with nixpkgs, not with the
      # project's toolchain.
      rustAnalyzer = pkgs.writeShellScriptBin "rust-analyzer" ''
        exec "$(${rustupBin} which --toolchain "${defaultToolchain}" rust-analyzer)" "$@"
      '';
      targets =
        if pkgs.stdenv.hostPlatform.isDarwin then
          [
            "x86_64-apple-darwin"
            "aarch64-apple-darwin"
          ]
        else
          [
            "x86_64-unknown-linux-gnu"
            "aarch64-unknown-linux-gnu"
          ];
      # Quoted by hand rather than with lib.escapeShellArgs, which leaves safe
      # words unquoted.
      shellWords = lib.concatMapStringsSep " " (w: "\"${w}\"");
      inherit (atelierLib) failures;
      # `just switch` would apply this repo's own example config on a consumer
      # machine, so the detail only says to switch again.
      record =
        what:
        "{ ${
          failures.record {
            step = "rustup ${what}";
            detail = "switch again to retry";
          }
        } }";
    in
    {
      # Toolchains live in ~/.rustup, outside the store, so rustup's proxies can
      # honor a project's rust-toolchain.toml and several channels can sit side
      # by side. See docs/adr/0001-rustup-manages-rust-toolchains.md.

      assertions = [
        {
          assertion = builtins.elem defaultToolchain toolchains;
          message = "atelier.features.lang-rust.defaultToolchain (${defaultToolchain}) must be one of atelier.features.lang-rust.toolchains.";
        }
      ];

      home.packages = with pkgs; [
        rustup
        (lib.hiPrio rustAnalyzer)

        # Cargo tools
        cargo-edit
        cargo-expand
        cargo-audit
        cargo-nextest
        bacon
        samply
        watchexec
        cargo-seek
        cargo-generate
        cargo-shear
      ];

      # Install-if-missing, never update: a switch must not depend on the network
      # or pull every channel each time. Components and targets are re-added to a
      # toolchain that already exists, a no-op once they are present. Failures
      # are recorded rather than aborting, like mkNativeInstaller.
      home.activation.rustupToolchains = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        _rustup() {
          if [ "$(id -u)" -eq 0 ]; then
            # darwin-rebuild switch runs as root; ~/.rustup must stay user-owned.
            /usr/bin/sudo -u ${user.username} env HOME="$HOME" ${rustupBin} "$@"
          else
            ${rustupBin} "$@"
          fi
        }
        for _tc in ${shellWords toolchains}; do
          if [ ! -d "$HOME/.rustup/toolchains/$_tc-${host}" ]; then
            echo "installing the Rust $_tc toolchain via rustup..."
            $DRY_RUN_CMD _rustup toolchain install "$_tc" --profile minimal \
              --component ${lib.concatStringsSep "," components} \
              --target ${lib.concatStringsSep "," targets} \
              || ${record "toolchain install $_tc"}
          else
            $DRY_RUN_CMD _rustup component add --toolchain "$_tc" ${shellWords components} \
              >/dev/null 2>&1 || ${record "component add for $_tc"}
            $DRY_RUN_CMD _rustup target add --toolchain "$_tc" ${shellWords targets} \
              >/dev/null 2>&1 || ${record "target add for $_tc"}
          fi
        done
        $DRY_RUN_CMD _rustup default "${defaultToolchain}" >/dev/null \
          || ${record "default ${defaultToolchain}"}
      '';
    };
}
