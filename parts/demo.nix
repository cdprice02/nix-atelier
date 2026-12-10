# `nix run .#demo`: records docs/assets/nh-switch.gif from this checkout. The
# recorded machine is a scratch flake that imports flakeModules.default the
# way a consumer does, so the demo exercises the real entry point.
{ framework, ... }:
let
  inherit (framework) pkgsFor;
in
{
  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;

      fonts = pkgs.runCommand "demo-fonts" { } ''
        mkdir -p $out
        find ${pkgs.nerd-fonts.fira-code} ${pkgs.noto-fonts-monochrome-emoji} \
          \( -name 'FiraCodeNerdFontMono-*.ttf' -o -name 'NotoEmoji*.ttf' \) \
          -exec cp {} $out/ \;
      '';

      retime = pkgs.writeText "demo-retime.py" (builtins.readFile ./demo/retime.py);
    in
    {
      apps.demo = {
        type = "app";
        meta.description = "Re-record docs/assets/nh-switch.gif (nh diff, minimal to full)";
        program = pkgs.lib.getExe (
          pkgs.writeShellApplication {
            name = "demo";
            runtimeInputs = [
              pkgs.nh
              pkgs.asciinema
              pkgs.asciinema-agg
              pkgs.python3
            ];
            runtimeEnv = {
              DEMO_FONTS = "${fonts}";
              DEMO_RETIME = "${retime}";
            };
            text = builtins.readFile ./demo/record.sh;
          }
        );
      };
    };
}
