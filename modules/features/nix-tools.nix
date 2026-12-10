{ mkFeature, ... }:
mkFeature {
  description = "the Nix language server and formatter";
  home =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        nixd
        nixfmt
      ];
    };
}
