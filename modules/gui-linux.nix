{
  config,
  pkgs,
  lib,
  atelierLib,
  ...
}:
let
  inherit (atelierLib) browsers;
  system = pkgs.stdenv.hostPlatform.system;
  choice = config.atelier.gui.defaultBrowser;
  valid = browsers.namesFor "linux" system;
  fallback = browsers.entryFor "linux" system (browsers.defaultFor "linux" system);
  # An invalid choice is reported by the assertion below; falling back keeps
  # the package list from failing first with a less helpful error.
  chosen = browsers.entryFor "linux" system choice;
in
{
  imports = [ ./gui.nix ];

  atelier.gui.defaultBrowser = lib.mkDefault (browsers.defaultFor "linux" system);

  assertions = [
    {
      assertion = builtins.elem choice valid;
      message = "atelier.gui.defaultBrowser = \"${choice}\" is not available on ${system}; use ${browsers.orList valid}.";
    }
  ];

  # The arch's own fallback is installed whichever is chosen.
  home.packages = lib.unique [
    pkgs.${fallback.package}
    pkgs.${chosen.package}
  ];

  xdg.mimeApps = {
    enable = true;
    defaultApplications = lib.genAttrs [
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "text/html"
    ] (_: [ chosen.desktop ]);
  };

  # Without it fontconfig never looks in the Nix profile, so alacritty
  # can't find the fonts above and silently falls back to a system font.
  fonts.fontconfig.enable = true;

  programs = {
    alacritty.settings.window.decorations = "none";
    git.settings = {
      credential.helper = lib.mkForce "store";
    };
  };
}
