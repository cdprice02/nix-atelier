# Everything on a darwin system that needs a desktop, in one module gated on
# the Config's `atelier.gui.enable`: the default browser and its casks, the
# desktop app casks features contribute, and copied app bundles. A headless
# Config gets none of it. Nothing else on the darwin side checks the GUI flag.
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
  inherit (atelierLib)
    failures
    asUser
    doctorChecks
    browsers
    ;
  system = pkgs.stdenv.hostPlatform.system;

  # The choice is a per-Config Home Manager option (atelier.gui.defaultBrowser,
  # modules/gui.nix); the system side only applies it, so one setting reaches
  # both halves. A value darwin cannot install is rejected by an assertion in
  # modules/gui-darwin.nix; falling back to the default keeps the lookups from
  # failing first with a less helpful error.
  entryOf = chosen: browsers.entryFor "darwin" system chosen;
  entry = entryOf hmConfig.atelier.gui.defaultBrowser;
  browser = entry.name;
  inherit (entry) handler app;
  # Chrome is installed whichever browser is chosen.
  chromeCask = (browsers.entry "darwin" "chrome").cask;

  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
  db = "${config.homebrew.prefix}/bin/defaultbrowser";
in
{
  options.atelier.gui.casks = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = ''
      Homebrew casks for desktop apps. A feature's darwin half adds its
      desktop app here instead of to `homebrew.casks`, so a Config without a
      GUI installs none of them.
    '';
  };

  config = lib.mkMerge [
    {
      # Gated inside the deferred module on the Home Manager user's own flag:
      # a condition that reads `hmConfig` cannot guard a definition `hmConfig`
      # itself depends on, which would be circular.
      atelier.homeManager =
        { config, lib, ... }:
        {
          config = lib.mkIf config.atelier.gui.enable {
            # Real `.app` bundles with their own icons, whatever the
            # stateVersion: Home Manager's default below 25.11 is a symlinked
            # apps directory, which Spotlight and the Dock handle poorly. A
            # Config can still override both.
            targets.darwin.copyApps.enable = lib.mkDefault true;
            targets.darwin.linkApps.enable = lib.mkDefault false;

            # The doctor lives in the user's Home Manager config, which cannot
            # see this module's handler, so the check is declared here beside
            # it.
            atelier.doctor.checks.default-browser = doctorChecks.defaultBrowser {
              tool = db;
              inherit (entryOf config.atelier.gui.defaultBrowser) handler;
              browser = (entryOf config.atelier.gui.defaultBrowser).name;
            };
          };
        };
    }
    (lib.mkIf hmConfig.atelier.gui.enable {
      homebrew = {
        brews = [ "defaultbrowser" ];
        casks = lib.unique (
          lib.optional (entry.cask != null) entry.cask ++ [ chromeCask ] ++ config.atelier.gui.casks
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
    })
  ];
}
