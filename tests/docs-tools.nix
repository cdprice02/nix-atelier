# The tool reference attributes every package to a section and refuses a page
# that cannot say where a package comes from. Pure eval over stand-in packages.
{ lib, mkEvalCheck, ... }:
let
  docsReference = import ../parts/docs/reference.nix { inherit lib; };

  pkg = pname: {
    inherit pname;
    meta.description = "the ${pname} tool";
  };
  core = pkg "coreutil";
  rust = pkg "cargo-thing";
  stray = pkg "stray";

  render =
    args:
    docsReference.toolsMd (
      {
        why = { };
        sections = [
          {
            title = "Always on";
            packages = [ core ];
          }
          {
            title = "`lang-rust`";
            packages = [ rust ];
          }
        ];
        installed = [
          core
          rust
        ];
      }
      // args
    );

  page = render { };
  withInstaller = render {
    sections = [
      {
        title = "`claude`";
        packages = [ ];
        installers = [ "claude" ];
      }
    ];
    installed = [ ];
  };
  fails = args: !(builtins.tryEval (builtins.stringLength (render args))).success;
  has = lib.hasInfix;
in
{
  docs-tools = mkEvalCheck "docs-tools" {
    one-section-per-title = has "## Always on\n" page && has "## `lang-rust`\n" page;
    package-sits-under-its-section =
      let
        afterRust = lib.last (lib.splitString "## `lang-rust`" page);
      in
      has "### cargo-thing" afterRust && !(has "### coreutil" afterRust);
    native-installer-listed = has "Installed by its native installer: `claude`" withInstaller;
    section-without-installers-says-none-of-it = !(has "native installer" page);
    unreachable-package-fails = fails {
      installed = [
        core
        rust
        stray
      ];
    };
    stale-why-fails = fails { why.ghost = "named but never installed"; };
    why-for-a-sectioned-package-passes = !(fails { why.cargo-thing = "note"; });
  };
}
