# The desktop: default browser selection, the copied darwin apps, and what a
# headless darwin Config leaves out.
{
  inputs,
  lib,
  mkEvalCheck,
  mkFixture,
  testIdentity,
  tier,
  ...
}:
(
  # atelier.gui.defaultBrowser is one Home Manager option per Config: darwin's
  # system adapter installs the choice's cask plus Chrome and sets
  # `defaultbrowser`'s guard from it; Linux GUI falls back per arch
  # (google-chrome is x86_64-linux only). Values an OS cannot install fail an
  # assertion.
  let
    browsers = import ../modules/lib/browsers.nix { inherit lib; };
    darwinNames = map (b: b.name) browsers.tables.darwin;
    # Linux names paired with a system that builds them, so every table entry
    # gets a Config; an entry for each of the Linux systems the fixtures use.
    linuxSystems = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    linuxPairs = lib.concatMap (
      system: map (name: { inherit system name; }) (browsers.namesFor "linux" system)
    ) linuxSystems;
    pairName = p: "pair-${p.name}-${p.system}";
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
      configs.darwin.headless = {
        system = "aarch64-darwin";
        gui.enable = false;
      };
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
    pairs = mkFixture {
      configs.darwin = lib.genAttrs (map (n: "pair-${n}") darwinNames) (n: {
        system = "aarch64-darwin";
        modules = [ (browser (lib.removePrefix "pair-" n)) ];
      });
      configs.home = lib.listToAttrs (
        map (
          p:
          lib.nameValuePair (pairName p) {
            inherit (p) system;
            gui.enable = true;
            modules = [
              (tier "minimal")
              (browser p.name)
            ];
          }
        ) linuxPairs
      );
    };
    darwin = name: configs.darwinConfigurations.${name}.config;
    linux = name: configs.homeConfigurations.${name}.config;
    caskNames = name: map (c: c.name) (darwin name).homebrew.casks;
    brewNames = name: map (b: b.name) (darwin name).homebrew.brews;
    pkgNames = name: map (p: p.pname or p.name) (linux name).home.packages;
    handler = name: (linux name).xdg.mimeApps.defaultApplications."x-scheme-handler/https";
    pairAssertions = cfg: lib.filter (a: !a.assertion) cfg.assertions;
    pairChecks =
      (map (n: {
        name = "darwin-${n}-selectable";
        value =
          let
            cfg = pairs.darwinConfigurations."pair-${n}".config;
          in
          pairAssertions cfg == [ ]
          && (builtins.tryEval cfg.system.build.toplevel.drvPath).success
          && (
            n == "safari" || builtins.elem (browsers.entry "darwin" n).cask (map (c: c.name) cfg.homebrew.casks)
          );
      }) darwinNames)
      ++ map (p: {
        name = "linux-${p.name}-${p.system}-selectable";
        value =
          let
            cfg = pairs.homeConfigurations.${pairName p}.config;
          in
          pairAssertions cfg == [ ]
          &&
            cfg.xdg.mimeApps.defaultApplications."x-scheme-handler/https"
            == [ (lib.findFirst (b: b.name == p.name) null browsers.tables.linux).desktop ];
      }) linuxPairs;
    descriptionNames = lib.all (
      n:
      lib.hasInfix "`${n}`" configs.homeConfigurations.browser-x86.options.atelier.gui.defaultBrowser.description
    ) browsers.allNames;
    darwinHm = name: (darwin name).home-manager.users.${testIdentity.username};
    # An unavailable browser is an assertion, which throws when the activation
    # package or system closure is forced.
    builds = drv: (builtins.tryEval drv.drvPath).success;
    failedAssertions = name: map (a: a.message) (lib.filter (a: !a.assertion) (darwin name).assertions);
    activation = name: (darwin name).system.activationScripts.postActivation.text;

  in
  {
    default-browser = mkEvalCheck "default-browser" (
      {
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
        # A headless Mac evaluates and builds, and carries nothing that needs a
        # desktop: no browser, no desktop app casks, no default-handler step.
        darwin-headless-has-no-assertion-failures = failedAssertions "headless" == [ ];
        darwin-headless-builds = builds (darwin "headless").system.build.toplevel;
        darwin-headless-has-no-casks = caskNames "headless" == [ ];
        darwin-headless-has-no-defaultbrowser-tool =
          !(builtins.elem "defaultbrowser" (brewNames "headless"));
        darwin-headless-keeps-cli-brews = builtins.elem "coreutils" (brewNames "headless");
        darwin-headless-skips-default-handler = !(lib.hasInfix "defaultbrowser" (activation "headless"));
        darwin-headless-has-no-browser-doctor-check =
          !((darwinHm "headless").atelier.doctor.checks ? default-browser);
        darwin-headless-keeps-cli-features = builtins.elem "bitwarden-cli" (
          map (p: p.pname or p.name) (darwinHm "headless").home.packages
        );
        darwin-gui-keeps-desktop-casks = lib.all (c: builtins.elem c (caskNames "browser-default")) [
          "bitwarden"
          "tailscale-app"
        ];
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
        option-description-names-every-browser = descriptionNames;
      }
      // lib.listToAttrs pairChecks
    );
  }
)
// (
  # Every darwin Config gets copied `.app` bundles, whatever its stateVersion:
  # Home Manager's linkApps default would otherwise leave an older Config with a
  # symlinked apps directory, which Spotlight and the Dock treat poorly. A Config
  # can still override the defaults.
  let
    stateVersion = version: { home.stateVersion = lib.mkForce version; };
    configs = mkFixture {
      configs.darwin.apps-old = {
        system = "aarch64-darwin";
        modules = [ (stateVersion "24.05") ];
      };
      configs.darwin.apps-new = {
        system = "aarch64-darwin";
        modules = [ (stateVersion "26.11") ];
      };
      configs.darwin.apps-headless = {
        system = "aarch64-darwin";
        gui.enable = false;
        modules = [ (stateVersion "24.05") ];
      };
      configs.darwin.apps-linked = {
        system = "aarch64-darwin";
        modules = [
          (stateVersion "24.05")
          {
            targets.darwin.copyApps.enable = false;
            targets.darwin.linkApps.enable = true;
          }
        ];
      };
    };
    hm = name: configs.darwinConfigurations.${name}.config.home-manager.users.${testIdentity.username};
    copied = name: (hm name).targets.darwin.copyApps.enable;
    linked = name: (hm name).targets.darwin.linkApps.enable;
    activationNames = name: builtins.attrNames (hm name).home.activation;
    systemActivation =
      name: configs.darwinConfigurations.${name}.config.system.activationScripts.postActivation.text;

  in
  {
    darwin-copied-apps = mkEvalCheck "darwin-copied-apps" {
      old-state-version-copies = copied "apps-old";
      old-state-version-does-not-link = !(linked "apps-old");
      new-state-version-copies = copied "apps-new";
      new-state-version-does-not-link = !(linked "apps-new");
      headless-copies-no-apps = !(copied "apps-headless");
      config-can-override-copy = !(copied "apps-linked");
      config-can-override-link = linked "apps-linked";
      no-trampoline-input = !(inputs ? mac-app-util);
      no-trampoline-home-activation = !(builtins.elem "trampolineApps" (activationNames "apps-old"));
      no-trampoline-system-activation = !(lib.hasInfix "mac-app-util" (systemActivation "apps-old"));
    };
  }
)
