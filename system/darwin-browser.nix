{
  config,
  lib,
  user,
  ...
}:
let
  cfg = config.atelier.gui;

  # defaultbrowser's own name for each browser, and the cask that installs it
  # (null for Safari, which ships with macOS).
  casks = {
    duckduckgo = "duckduckgo";
    chrome = "google-chrome";
    firefox = "firefox";
    safari = null;
  };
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
    # The brew prefix is looked up rather than read from nix-darwin, whose
    # option for it is spelled differently across the two pinned releases.
    system.activationScripts.postActivation.text = ''
      for dir in /opt/homebrew/bin /usr/local/bin; do
        [ -x "$dir/defaultbrowser" ] && db="$dir/defaultbrowser" && break
      done
      if [ -n "''${db:-}" ]; then
        current="$(/usr/bin/sudo -u ${user.username} -H "$db" | /usr/bin/sed -n 's/^\* //p')"
        if [ "$current" != "${cfg.defaultBrowser}" ]; then
          echo "setting default browser to ${cfg.defaultBrowser}..." >&2
          /usr/bin/sudo -u ${user.username} -H "$db" ${cfg.defaultBrowser}
        fi
      fi
    '';
  };
}
