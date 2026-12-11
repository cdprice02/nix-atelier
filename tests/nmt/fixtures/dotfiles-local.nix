# Fixture for dotfiles-local.nix's nmt instance: repoints one entry at a local
# clone, declares one of its own, and swaps the claude-config repo.
_: {
  atelier.features.claude.configSource = ./claude-fixture;
  atelier.dotfiles = {
    nvim.source = "/home/live/nvim-config";
    extra = {
      source = ./dotfile-extra;
      target = ".config/extra";
    };
  };
}
