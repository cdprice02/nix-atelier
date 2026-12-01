{
  config,
  pkgs,
  lib,
  options,
  ...
}:
let
  compat = import ./lib/hm-compat.nix { inherit lib options; };
  guiBase = import ./lib/gui-base.nix { inherit pkgs; };

  # nixpkgs' google-chrome builds on x86_64-linux only; chromium is the
  # nearest equivalent everywhere else.
  fallbackBrowser = if pkgs.stdenv.hostPlatform.isx86_64 then "google-chrome" else "chromium";

  # Package and .desktop file for each choice. nixpkgs' chromium ships its
  # launcher as chromium-browser.desktop.
  browsers = {
    google-chrome = {
      package = pkgs.google-chrome;
      desktop = "google-chrome.desktop";
    };
    chromium = {
      package = pkgs.chromium;
      desktop = "chromium-browser.desktop";
    };
  };
  chosen = browsers.${config.atelier.gui.defaultBrowser};
in
{
  options.atelier.gui.defaultBrowser = lib.mkOption {
    type = lib.types.enum (builtins.attrNames browsers);
    default = fallbackBrowser;
    description = "Browser xdg-open hands http and https links to. DuckDuckGo has no Linux build, so the default is google-chrome on x86_64-linux and chromium elsewhere. The arch's own fallback is installed whichever is chosen.";
  };

  config = {
    home.packages = lib.unique (
      guiBase.packages
      ++ [
        pkgs.bitwarden-desktop
        browsers.${fallbackBrowser}.package
        chosen.package
      ]
    );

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
      alacritty = {
        enable = true;
        inherit (guiBase.alacritty) theme;
        settings = {
          window = guiBase.alacritty.window // {
            decorations = "none";
          };
          inherit (guiBase.alacritty)
            font
            colors
            scrolling
            selection
            mouse
            cursor
            ;
        };
      };

      vscode.enable = guiBase.vscodeEnable;

      # credential.helper for Linux GUI machines
      git = compat.gitConfig (
        guiBase.git
        // {
          credential.helper = lib.mkForce "store";
        }
      );
    };
  };
}
