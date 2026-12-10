# atelier.gui.defaultBrowser is one Home Manager option per Config: darwin's
# system adapter installs the choice's cask plus Chrome and sets
# `defaultbrowser`'s guard from it; Linux GUI falls back per arch
# (google-chrome is x86_64-linux only). Values an OS cannot install fail an
# assertion; so does a darwin Config without a GUI.
{
  lib,
  mkEvalCheck,
  mkFixture,
  tier,
  testIdentity,
  ...
}:
let
  browser = value: { atelier.gui.defaultBrowser = value; };
  configs = mkFixture {
    configs.darwin.browser-default.system = "aarch64-darwin";
    configs.darwin.browser-chrome = {
      system = "aarch64-darwin";
      modules = [ (browser "chrome") ];
    };
    configs.darwin.browser-firefox = {
      system = "aarch64-darwin";
      modules = [ (browser "firefox") ];
    };
    configs.darwin.browser-safari = {
      system = "aarch64-darwin";
      modules = [ (browser "safari") ];
    };
    configs.home.browser-x86 = {
      system = "x86_64-linux";
      gui.enable = true;
      modules = [ (tier "minimal") ];
    };
    configs.darwin.browser-bad = {
      system = "aarch64-darwin";
      modules = [ (browser "chromium") ];
    };
    configs.home.browser-x86-chromium = {
      system = "x86_64-linux";
      gui.enable = true;
      modules = [
        (tier "minimal")
        (browser "chromium")
      ];
    };
    configs.home.browser-arm-chrome = {
      system = "aarch64-linux";
      gui.enable = true;
      modules = [
        (tier "minimal")
        (browser "chrome")
      ];
    };
    configs.darwin.headless.system = "aarch64-darwin";
    configs.darwin.headless.gui.enable = false;
    configs.home.browser-headless = {
      system = "x86_64-linux";
      modules = [ (tier "minimal") ];
    };
    configs.home.browser-arm = {
      system = "aarch64-linux";
      gui.enable = true;
      modules = [ (tier "minimal") ];
    };
  };
  darwin = name: configs.darwinConfigurations.${name}.config;
  linux = name: configs.homeConfigurations.${name}.config;
  caskNames = name: map (c: c.name) (darwin name).homebrew.casks;
  pkgNames = name: map (p: p.pname or p.name) (linux name).home.packages;
  handler = name: (linux name).xdg.mimeApps.defaultApplications."x-scheme-handler/https";
  darwinHm = name: (darwin name).home-manager.users.${testIdentity.username};
  # An unavailable browser is an assertion, which throws when the activation
  # package or system closure is forced.
  builds = drv: (builtins.tryEval drv.drvPath).success;
  failedAssertions = name: map (a: a.message) (lib.filter (a: !a.assertion) (darwin name).assertions);
  activation = name: (darwin name).system.activationScripts.postActivation.text;
in
{
  default-browser = mkEvalCheck "default-browser" {
    darwin-installs-default-cask = builtins.elem "duckduckgo" (caskNames "browser-default");
    darwin-installs-chrome = builtins.elem "google-chrome" (caskNames "browser-default");
    darwin-installs-defaultbrowser-tool = builtins.elem "defaultbrowser" (
      map (b: b.name) (darwin "browser-default").homebrew.brews
    );
    darwin-default-is-duckduckgo =
      (darwinHm "browser-default").atelier.gui.defaultBrowser == "duckduckgo";
    darwin-chrome-option = (darwinHm "browser-chrome").atelier.gui.defaultBrowser == "chrome";
    darwin-activation-sets-default-handler = lib.hasInfix " browser \\\n" (
      activation "browser-default"
    );
    darwin-activation-sets-chrome-handler = lib.hasInfix " chrome \\\n" (activation "browser-chrome");
    darwin-activation-sets-firefox-handler = lib.hasInfix " firefox \\\n" (
      activation "browser-firefox"
    );
    darwin-activation-sets-safari-handler = lib.hasInfix " safari \\\n" (activation "browser-safari");
    darwin-firefox-default-installs-firefox = builtins.elem "firefox" (caskNames "browser-firefox");
    darwin-default-system-builds = builds (darwin "browser-default").system.build.toplevel;
    darwin-unavailable-browser-fails = !(builds (darwin "browser-bad").system.build.toplevel);
    # A headless Mac is unsupported: it must fail with a message that says so,
    # not with a missing-attribute error from the browser module.
    darwin-headless-fails-assertion = lib.any (lib.hasInfix "atelier.gui.enable") (
      failedAssertions "headless"
    );
    darwin-gui-passes-headless-assertion = failedAssertions "browser-default" == [ ];
    linux-x86-activation-builds = builds (linux "browser-x86").home.activationPackage;
    linux-arm-chrome-fails = !(builds (linux "browser-arm-chrome").home.activationPackage);
    linux-x86-chromium-handler = handler "browser-x86-chromium" == [ "chromium-browser.desktop" ];
    darwin-chrome-default-skips-duckduckgo = !(builtins.elem "duckduckgo" (caskNames "browser-chrome"));
    darwin-chrome-default-installs-chrome = builtins.elem "google-chrome" (caskNames "browser-chrome");
    linux-x86-installs-chrome = builtins.elem "google-chrome" (pkgNames "browser-x86");
    linux-x86-handler = handler "browser-x86" == [ "google-chrome.desktop" ];
    linux-arm-installs-chromium = builtins.elem "chromium" (pkgNames "browser-arm");
    linux-arm-skips-chrome = !(builtins.elem "google-chrome" (pkgNames "browser-arm"));
    linux-arm-handler = handler "browser-arm" == [ "chromium-browser.desktop" ];
  };
}
