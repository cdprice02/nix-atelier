{ pkgs, lib, ... }:
let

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
in
{
  # Runtime-tool PATH and writable install prefixes (cargo/npm/uv/bun/pixi)
  # live in modules/env.nix, imported alongside this module for every profile.
  home.packages = with pkgs; [
    # Home Manager: needed for setup across all profiles and devices
    pkgs.home-manager

    # just: task runner / discoverability layer (`just --list` shows all commands)
    # nh: what `just switch` calls (see justfile) instead of raw
    # darwin-rebuild/home-manager, needs to be on every profile's PATH
    # before the first nh-based switch runs, same bootstrap requirement as
    # just itself, so it lives here rather than in a feature that could be
    # excluded.
    just
    nh

    # core is what any machine wants; shell-tools is the interactive
    # comfort layer. These have genuine bootstrap/scripting/ops value
    # independent of an interactive session: a headless `minimal`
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
}
