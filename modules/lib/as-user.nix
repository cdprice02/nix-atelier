# Runs a command as the target user when activation runs as root.
# `darwin-rebuild switch` activates as root, so anything an activation step
# creates under the user's home must be made by that user, or the files end up
# root-owned and later user-level runs fail on them.
#
# `define` renders a shell function named `name`: `<name> cmd args...` runs
# the command as `user` when the script is root and directly otherwise.
# Redefining it in the same script is harmless, so each step defines it
# rather than depending on another step having run first.
#
# `env` is extra environment (name to shell word) for the command; it joins
# the one `env` the root branch already needs, so neither branch stacks two.
#
# `home` is a shell word handed to the target user as HOME. Without one,
# `sudo -H` gives the target user their own home, which a system activation
# script needs because root's HOME is not the user's.
{
  name = "_atelier_as_user";

  define =
    {
      user,
      home ? null,
      env ? { },
    }:
    let
      assigns = builtins.attrValues (builtins.mapAttrs (k: v: "${k}=${v}") env);
      envWords = builtins.concatStringsSep " " (
        (if home == null then [ ] else [ "HOME=${home}" ]) ++ assigns
      );
      envCmd = if envWords == "" then "" else "env ${envWords} ";
    in
    ''
      _atelier_as_user() {
        if [ "$(id -u)" -eq 0 ]; then
          /usr/bin/sudo -u ${user} ${if home == null then "-H " else ""}${envCmd}"$@"
        else
          ${if assigns == [ ] then "" else "env ${builtins.concatStringsSep " " assigns} "}"$@"
        fi
      }
    '';
}
