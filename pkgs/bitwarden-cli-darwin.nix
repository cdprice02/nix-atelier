# Bitwarden's own prebuilt release binary, wrapped for macOS: nixpkgs builds
# the CLI from source, which is the Linux path. The `oss` build is the
# GPL-only one nixpkgs also packages. Bump by changing version and hash (set
# the hash to "" and build; Nix prints the right one).
{
  lib,
  stdenvNoCC,
  fetchzip,
}:
let
  version = "2026.11.2";
  asset = {
    name = "bw-oss-macos-arm64";
    hash = "sha256-L9/nXIomcppfgcQdqI0RvdaLB78Fnpm2fO80JFIBbQg=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "bitwarden-cli";
  inherit version;
  src = fetchzip {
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
