# Repo rules that are not one feature's behaviour: the generated tool
# reference and the single owner of the Home Manager user lookup.
{
  lib,
  mkEvalCheck,
  pkgs,
  self,
  ...
}:
(
  # The tool reference attributes every package to a section and refuses a page
  # that cannot say where a package comes from. Pure eval over stand-in packages.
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
)
//

  # The Home Manager user is keyed by username in one module,
  # system/home-manager.nix; every other system module and the framework reach
  # the user's config through the `hmConfig` argument or the
  # `atelier.homeManager` option it provides, so a change to how the user is
  # keyed is made once. Tests read the keyed attribute directly and are out of
  # scope.
  {
    hm-lookup = pkgs.runCommand "hm-lookup" { nativeBuildInputs = [ pkgs.gnugrep ]; } ''
      cd ${self}
      hits=$(grep -rlF 'home-manager.users' --include='*.nix' flake.nix lib modules system parts \
        | grep -vxF system/home-manager.nix || true)
      if [ -n "$hits" ]; then
        echo "home-manager.users is reached outside system/home-manager.nix:" >&2
        echo "$hits" >&2
        exit 1
      fi
      touch $out
    '';
  }
