# Fixture for dotfiles.nix's nmt instance: repoints one entry at a local
# clone and declares one of its own.
_: {
  atelier.dotfiles = {
    nvim.source = "/home/live/nvim-config";
    extra = {
      source = ./dotfile-extra;
      target = ".config/extra";
    };
  };
}
