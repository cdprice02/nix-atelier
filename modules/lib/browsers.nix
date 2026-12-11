# The browsers each OS can install, one table per OS and the only place a
# browser is described. The option enum, the per-OS availability assertions,
# the generated option description, the darwin cask and default-handler
# setup, and the Linux package and desktop file all read these tables.
#
# Each table is ordered: the first entry the system can install is the OS
# default, and the fallback an unavailable choice resolves to so that the
# assertion, not a failed lookup, reports it.
#
#   darwin entry: name, cask (null when macOS ships the app), handler (the
#                 name `defaultbrowser` lists it under), app (install path)
#   linux entry : name, package (a nixpkgs attribute), desktop (its launcher),
#                 systems (where nixpkgs builds it; every system when absent)
{ lib }:
let
  tables = {
    darwin = [
      {
        name = "duckduckgo";
        cask = "duckduckgo";
        # DuckDuckGo's bundle id ends in `.browser`, so the tool calls it
        # `browser`, not `duckduckgo`.
        handler = "browser";
        app = "/Applications/DuckDuckGo.app";
      }
      {
        name = "chrome";
        cask = "google-chrome";
        handler = "chrome";
        app = "/Applications/Google Chrome.app";
      }
      {
        name = "firefox";
        cask = "firefox";
        handler = "firefox";
        app = "/Applications/Firefox.app";
      }
      {
        name = "safari";
        cask = null;
        handler = "safari";
        app = "/Applications/Safari.app";
      }
    ];
    linux = [
      {
        name = "chrome";
        package = "google-chrome";
        desktop = "google-chrome.desktop";
        systems = [ "x86_64-linux" ];
      }
      {
        name = "chromium";
        package = "chromium";
        # nixpkgs' chromium ships its launcher as chromium-browser.desktop.
        desktop = "chromium-browser.desktop";
      }
    ];
  };

  available = os: system: lib.filter (b: !(b ? systems) || lib.elem system b.systems) tables.${os};

  names = map (b: b.name);

  # "a", "a or b", "a, b or c"
  orList =
    xs:
    if lib.length xs <= 1 then
      lib.concatStrings xs
    else
      "${lib.concatStringsSep ", " (lib.init xs)} or ${lib.last xs}";

  describeOs =
    os: label:
    let
      entry =
        b:
        "`${b.name}`" + lib.optionalString (b ? systems) " (${lib.concatStringsSep ", " b.systems} only)";
    in
    "on ${label} ${lib.concatMapStringsSep ", " entry tables.${os}}";
in
{
  inherit tables orList;

  # Every name any OS accepts: the option's enum.
  allNames = lib.unique (lib.concatMap names (lib.attrValues tables));

  # The option description's per-OS lists.
  description = "${describeOs "darwin" "darwin"}; ${describeOs "linux" "Linux"}";

  # The names the system can install.
  namesFor = os: system: names (available os system);

  # The OS default on this system.
  defaultFor = os: system: (lib.head (available os system)).name;

  # The entry for `name`, or the OS default's when the system cannot install it.
  entryFor =
    os: system: name:
    let
      candidates = available os system;
    in
    lib.findFirst (b: b.name == name) (lib.head candidates) candidates;

  # The entry for `name` regardless of system.
  entry = os: name: lib.findFirst (b: b.name == name) null tables.${os};
}
