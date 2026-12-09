# Every atelier.* option documents itself. Pure eval, over the options of the
# broadest home config so feature-module options are included.
{
  lib,
  self,
  mkEvalCheck,
  ...
}:
let
  # `_module.*` entries are the module system's own plumbing under each
  # submodule option, not options this repo declares.
  undescribed =
    options:
    map (d: d.name) (
      lib.filter (
        d:
        lib.hasPrefix "atelier." d.name
        && !(lib.hasInfix "._module." d.name)
        && d.description or null == null
      ) (lib.optionAttrSetToDocList options)
    );

  # Proves the detector itself: a module declaring one described and one
  # undescribed option must report exactly the latter.
  probe =
    (lib.evalModules {
      modules = [
        {
          options.atelier.described = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "present";
          };
          options.atelier.bare = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
        }
      ];
    }).options;
in
{
  option-descriptions = mkEvalCheck "option-descriptions" {
    detector-flags-an-undescribed-option = undescribed probe == [ "atelier.bare" ];
    every-atelier-option-has-a-description =
      undescribed self.homeConfigurations.full-gui.options == [ ];
  };
}
