# Check bodies for atelier.doctor.checks, one per kind of machine fact. They
# live here, taking paths as arguments, so a flake check can run them against
# fixtures; the feature module that owns each fact supplies the real paths.
# An empty input would make an empty shell function (a syntax error), so
# callers add the check only when there is something to check. Only facts
# that need the running machine belong here; what eval can know is an
# assertion or a flake check.
{ lib }:
let
  q = lib.escapeShellArg;
in
{
  # Each binary is a native-installer target: present means executable.
  binaries = specs: ''
    local -a names=(${lib.concatMapStringsSep " " (s: q s.binary) specs})
    local -a paths=(${lib.concatMapStringsSep " " (s: q s.path) specs})
    local i
    for i in "''${!names[@]}"; do
      if [ ! -x "''${paths[i]}" ]; then
        problem "''${names[i]} is not installed at ''${paths[i]}; switch again to run its installer"
      fi
    done
  '';

  # Presence only: the test is `-s`, and nothing here ever reads the file.
  secrets = paths: ''
    local -a names=(${lib.concatMapStringsSep " " q (builtins.attrNames paths)})
    local -a paths=(${lib.concatMapStringsSep " " q (builtins.attrValues paths)})
    local i
    for i in "''${!names[@]}"; do
      if [ ! -s "''${paths[i]}" ]; then
        problem "secret ''${names[i]} is not decrypted (nothing at ''${paths[i]}); check the age key and switch again"
      fi
    done
  '';

  # `tool` is the defaultbrowser binary, which lists each browser by its
  # handler name and marks the current one with a leading `* `. Compares
  # handler names, not the atelier.gui.defaultBrowser value, because the two
  # differ (DuckDuckGo is `browser`).
  defaultBrowser =
    {
      tool,
      handler,
      browser,
    }:
    ''
      local tool=${q tool} line now=""
      if [ ! -x "$tool" ]; then
        problem "defaultbrowser is not installed at $tool, so the default browser cannot be read"
        return
      fi
      while IFS= read -r line; do
        case "$line" in "* "*) now=''${line#"* "} ;; esac
      done < <("$tool")
      if [ "$now" != ${q handler} ]; then
        problem "default browser is '$now', but this config sets ${browser} (${handler}); switch again"
      fi
    '';
}
