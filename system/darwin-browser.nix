{
  config,
  lib,
  user,
  ...
}:
let
  cfg = config.atelier.gui;
  failures = import ../modules/lib/activation-failures.nix;

  # defaultbrowser's own name for each browser, and the cask that installs it
  # (null for Safari, which ships with macOS).
  casks = {
    duckduckgo = "duckduckgo";
    chrome = "google-chrome";
    firefox = "firefox";
    safari = null;
  };

  apps = {
    duckduckgo = "/Applications/DuckDuckGo.app";
    chrome = "/Applications/Google Chrome.app";
    firefox = "/Applications/Firefox.app";
    safari = "/Applications/Safari.app";
  };

  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
  db = "${config.homebrew.prefix}/bin/defaultbrowser";
in
{
  options.atelier.gui.defaultBrowser = lib.mkOption {
    type = lib.types.enum (builtins.attrNames casks);
    default = "duckduckgo";
    description = "Browser macOS hands http and https links to, in `defaultbrowser`'s own naming. Its cask is installed and it is set as the default during activation. Chrome is installed whichever is chosen.";
  };

  config = {
    homebrew = {
      brews = [ "defaultbrowser" ];
      casks = lib.unique (
        lib.optional (casks.${cfg.defaultBrowser} != null) casks.${cfg.defaultBrowser}
        ++ [ "google-chrome" ]
      );
    };

    # macOS shows a confirmation dialog on every change of default browser,
    # even to the one already set, so the handler is read first and
    # `defaultbrowser` only runs on a difference. It writes the invoking
    # user's LaunchServices preferences, so it runs as that user, not root.
    # A cask installed moments earlier is not yet a registered http handler
    # until LaunchServices sees the app, so it is registered first; if setting
    # still fails, the step is recorded and fails the switch at its end, and
    # the next switch retries because the handler still differs.
    system.activationScripts.postActivation.text = ''
      if [ -x ${db} ]; then
        current="$(/usr/bin/sudo -u ${user.username} -H ${db} | /usr/bin/sed -n 's/^\* //p')"
        if [ "$current" != "${cfg.defaultBrowser}" ]; then
          echo "setting default browser to ${cfg.defaultBrowser}..." >&2
          if [ -d "${apps.${cfg.defaultBrowser}}" ]; then
            if ! /usr/bin/sudo -u ${user.username} -H ${lsregister} -f "${apps.${cfg.defaultBrowser}}"; then
              echo "note: could not register ${cfg.defaultBrowser} with LaunchServices; setting it may fail" >&2
            fi
          fi
          /usr/bin/sudo -u ${user.username} -H ${db} ${cfg.defaultBrowser} || {
            ${failures.record {
              step = "default browser ${cfg.defaultBrowser}";
              detail = "switch again to retry";
            }}
          }
        fi
      fi
    '';
  };
}
