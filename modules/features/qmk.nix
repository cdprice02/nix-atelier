{ mkFeature, ... }:
mkFeature {
  description = "the QMK keyboard firmware tooling";
  home =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.qmk ];
    };
}
