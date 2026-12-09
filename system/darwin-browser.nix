{
  config,
  lib,
  user,
  ...
}:
let
  # The choice is a per-Config Home Manager option (atelier.gui.defaultBrowser,
  # modules/gui.nix); the system side only applies it, so one setting reaches
  # both halves.
  chosen = config.home-manager.users.${user.username}.atelier.gui.defaultBrowser;
  failures = import ../modules/lib/activation-failures.nix;

  # The cask that installs each browser (null for Safari, which ships with
  # macOS).
  casks = {
    duckduckgo = "duckduckgo";
    chrome = "google-chrome";
    firefox = "firefox";
    safari = null;
  };

  # The name `defaultbrowser` lists each browser under. DuckDuckGo's bundle id
  # ends in `.browser`, so the tool calls it `browser`, not `duckduckgo`.
  handlers = {
    duckduckgo = "browser";
    chrome = "chrome";
    firefox = "firefox";
    safari = "safari";
  };

  # A value darwin cannot install is rejected by an assertion in
  # modules/gui-darwin.nix; falling back keeps the lookups below from failing
  # first with a less helpful error.
  browser = if casks ? ${chosen} then chosen else "duckduckgo";

  handler = handlers.${browser};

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
  config = {
    # The doctor lives in the user's Home Manager config, which cannot see
    # this module's handler, so the check is declared here beside it.
    home-manager.users.${user.username}.atelier.doctor.checks.default-browser =
      (import ../lib/doctorChecks.nix { inherit lib; }).defaultBrowser
        {
          tool = db;
          inherit handler;
          inherit browser;
        };

    homebrew = {
      brews = [ "defaultbrowser" ];
      casks = lib.unique (
        lib.optional (casks.${browser} != null) casks.${browser} ++ [ "google-chrome" ]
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
        if [ "$current" != "${handler}" ]; then
          echo "setting default browser to ${browser}..." >&2
          if [ -d "${apps.${browser}}" ]; then
            if ! /usr/bin/sudo -u ${user.username} -H ${lsregister} -f "${apps.${browser}}"; then
              echo "note: could not register ${browser} with LaunchServices; setting it may fail" >&2
            fi
          fi
          /usr/bin/sudo -u ${user.username} -H ${db} ${handler} \
            || {
              ${failures.record {
                step = "default browser ${browser}";
                detail = "switch again to retry";
              }}
            }
        fi
      fi
    '';
  };
}
