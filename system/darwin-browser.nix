{
  config,
  lib,
  pkgs,
  user,
  atelierLib,
  hmConfig,
  ...
}:
let
  # The choice is a per-Config Home Manager option (atelier.gui.defaultBrowser,
  # modules/gui.nix); the system side only applies it, so one setting reaches
  # both halves.
  chosen = hmConfig.atelier.gui.defaultBrowser;
  inherit (atelierLib)
    failures
    asUser
    doctorChecks
    browsers
    ;
  system = pkgs.stdenv.hostPlatform.system;

  # A value darwin cannot install is rejected by an assertion in
  # modules/gui-darwin.nix; falling back to the default keeps the lookups
  # below from failing first with a less helpful error.
  entry = browsers.entryFor "darwin" system chosen;
  browser = entry.name;
  inherit (entry) handler app;
  # Chrome is installed whichever browser is chosen.
  chromeCask = (browsers.entry "darwin" "chrome").cask;

  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
  db = "${config.homebrew.prefix}/bin/defaultbrowser";
in
{
  config = {
    # The doctor lives in the user's Home Manager config, which cannot see
    # this module's handler, so the check is declared here beside it.
    atelier.homeManager.atelier.doctor.checks.default-browser = doctorChecks.defaultBrowser {
      tool = db;
      inherit handler;
      inherit browser;
    };

    homebrew = {
      brews = [ "defaultbrowser" ];
      casks = lib.unique (lib.optional (entry.cask != null) entry.cask ++ [ chromeCask ]);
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
      ${asUser.define { user = user.username; }}
      if [ -x ${db} ]; then
        current="$(${asUser.name} ${db} | /usr/bin/sed -n 's/^\* //p')"
        if [ "$current" != "${handler}" ]; then
          echo "setting default browser to ${browser}..." >&2
          if [ -d "${app}" ]; then
            if ! ${asUser.name} ${lsregister} -f "${app}"; then
              echo "note: could not register ${browser} with LaunchServices; setting it may fail" >&2
            fi
          fi
          ${asUser.name} ${db} ${handler} \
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
