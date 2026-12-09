# atelier.gui.defaultBrowser: darwin installs the default's cask plus Chrome
# and feeds `defaultbrowser`'s guard from the option; Linux GUI falls back
# per arch (google-chrome is x86_64-linux only).
{
  lib,
  mkEvalCheck,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  configs = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.darwin.browser-default.system = "aarch64-darwin";
    configs.darwin.browser-chrome = {
      system = "aarch64-darwin";
      systemConfig.atelier.gui.defaultBrowser = "chrome";
    };
    configs.darwin.browser-firefox = {
      system = "aarch64-darwin";
      systemConfig.atelier.gui.defaultBrowser = "firefox";
    };
    configs.darwin.browser-safari = {
      system = "aarch64-darwin";
      systemConfig.atelier.gui.defaultBrowser = "safari";
    };
    configs.home.browser-x86 = {
      system = "x86_64-linux";
      withGui = true;
      tier = "minimal";
    };
    configs.home.browser-headless = {
      system = "x86_64-linux";
      tier = "minimal";
    };
    configs.home.browser-arm = {
      system = "aarch64-linux";
      withGui = true;
      tier = "minimal";
    };
  };
  darwin = name: configs.darwinConfigurations.${name}.config;
  linux = name: configs.homeConfigurations.${name}.config;
  caskNames = name: map (c: c.name) (darwin name).homebrew.casks;
  pkgNames = name: map (p: p.pname or p.name) (linux name).home.packages;
  handler = name: (linux name).xdg.mimeApps.defaultApplications."x-scheme-handler/https";
  gui = name: (darwin name).atelier.gui;
in
{
  default-browser = mkEvalCheck "default-browser" {
    darwin-installs-bitwarden = builtins.elem "bitwarden" (caskNames "browser-default");
    darwin-installs-default-cask = builtins.elem "duckduckgo" (caskNames "browser-default");
    darwin-installs-chrome = builtins.elem "google-chrome" (caskNames "browser-default");
    darwin-installs-defaultbrowser-tool = builtins.elem "defaultbrowser" (
      map (b: b.name) (darwin "browser-default").homebrew.brews
    );
    darwin-default-is-duckduckgo = (gui "browser-default").defaultBrowser == "duckduckgo";
    darwin-default-handler = (gui "browser-default").defaultBrowserHandler == "browser";
    darwin-chrome-handler = (gui "browser-chrome").defaultBrowserHandler == "chrome";
    darwin-firefox-handler = (gui "browser-firefox").defaultBrowserHandler == "firefox";
    darwin-safari-handler = (gui "browser-safari").defaultBrowserHandler == "safari";
    darwin-activation-sets-handler = lib.hasInfix " browser \\\n" (darwin "browser-default")
    .system.activationScripts.postActivation.text;
    darwin-chrome-default-skips-duckduckgo = !(builtins.elem "duckduckgo" (caskNames "browser-chrome"));
    darwin-chrome-default-installs-chrome = builtins.elem "google-chrome" (caskNames "browser-chrome");
    linux-x86-installs-bitwarden = builtins.elem "bitwarden-desktop" (pkgNames "browser-x86");
    linux-arm-installs-bitwarden = builtins.elem "bitwarden-desktop" (pkgNames "browser-arm");
    linux-headless-skips-bitwarden = !(builtins.elem "bitwarden-desktop" (pkgNames "browser-headless"));
    linux-x86-installs-chrome = builtins.elem "google-chrome" (pkgNames "browser-x86");
    linux-x86-handler = handler "browser-x86" == [ "google-chrome.desktop" ];
    linux-arm-installs-chromium = builtins.elem "chromium" (pkgNames "browser-arm");
    linux-arm-skips-chrome = !(builtins.elem "google-chrome" (pkgNames "browser-arm"));
    linux-arm-handler = handler "browser-arm" == [ "chromium-browser.desktop" ];
  };
}
