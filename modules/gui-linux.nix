{
  config,
  pkgs,
  lib,
  options,
  ...
}:
let
  compat = import ./lib/hm-compat.nix { inherit lib options; };

  # nixpkgs' google-chrome builds on x86_64-linux only; chromium is the
  # nearest equivalent everywhere else.
  hasChrome = pkgs.stdenv.hostPlatform.isx86_64;
  fallbackBrowser = if hasChrome then "chrome" else "chromium";

  # Package and .desktop file for each choice. nixpkgs' chromium ships its
  # launcher as chromium-browser.desktop.
  browsers = {
    chrome = {
      package = pkgs.google-chrome;
      desktop = "google-chrome.desktop";
    };
    chromium = {
      package = pkgs.chromium;
      desktop = "chromium-browser.desktop";
    };
  };
  choice = config.atelier.gui.defaultBrowser;
  valid = browsers ? ${choice} && (choice != "chrome" || hasChrome);
  # An invalid choice is reported by the assertion below; falling back keeps
  # the package list from failing first with a less helpful error.
  chosen = if valid then browsers.${choice} else browsers.${fallbackBrowser};
in
{
  imports = [ ./gui.nix ];

  atelier.gui.defaultBrowser = lib.mkDefault fallbackBrowser;

  assertions = [
    {
      assertion = valid;
      message = "atelier.gui.defaultBrowser = \"${choice}\" is not available on ${pkgs.stdenv.hostPlatform.system}; use ${
        if hasChrome then "chrome or chromium" else "chromium"
      }.";
    }
  ];

  # The arch's own fallback is installed whichever is chosen.
  home.packages = lib.unique [
    browsers.${fallbackBrowser}.package
    chosen.package
    pkgs.bitwarden-desktop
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
    git = compat.gitConfig {
      credential.helper = lib.mkForce "store";
    };
  };
}
