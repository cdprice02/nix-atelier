# atelier.dotfiles: personal config trees linked into HOME. A module that
# owns a tree (the claude feature, git) declares its entry with the pinned
# flake input as the default source, so a fresh Config gets it read-only from
# the store with no clone and no key. Pointing `source` at a local clone
# links that clone instead, which keeps it editable in place.
#
# A store source becomes a real directory holding a link per file, not one
# link to the read-only store directory: the tools that own these trees (Claude
# Code under ~/.claude) write new files beside the linked ones.
{ config, lib, ... }:
let
  # A store path is already immutable and must be linked as is; anything else
  # is a live checkout, linked by path so edits show up without a switch.
  inStore = source: lib.hasPrefix "${builtins.storeDir}/" (toString source);
in
{
  options.atelier.dotfiles = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          source = lib.mkOption {
            type = lib.types.pathWith { absolute = true; };
            description = "Directory to link: the pinned flake input by default, or an absolute path to a local clone for live editing. Only a path outside the Nix store is linked live.";
          };
          target = lib.mkOption {
            type = lib.types.str;
            example = ".config/nvim";
            description = "Where the link goes, relative to the home directory.";
          };
        };
      }
    );
    default = { };
    example = lib.literalExpression ''{ nvim.source = "/home/me/repos/nvim-config"; }'';
    description = "Config directories linked into the home directory, by name. Entries the enabled features declare take their pinned flake input as the default source; set `source` to edit a local clone instead.";
  };

  config.home.file = lib.mapAttrs' (
    _: dotfile:
    lib.nameValuePair dotfile.target {
      source =
        if inStore dotfile.source then
          dotfile.source
        else
          config.lib.file.mkOutOfStoreSymlink (toString dotfile.source);
      recursive = inStore dotfile.source;
    }
  ) config.atelier.dotfiles;
}
