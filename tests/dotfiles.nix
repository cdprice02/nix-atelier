# atelier.dotfiles: each entry defaults to its pinned flake input, linked
# from the store at its target; a local `source` is linked live instead;
# excluding the feature that owns an entry drops it.
{
  lib,
  self,
  mkEvalCheck,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  configs = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.home = {
      fresh = {
        system = "x86_64-linux";
      };
      live = {
        system = "x86_64-linux";
        extraConfig.atelier.dotfiles.nvim.source = "/home/testuser/repos/nvim-config";
      };
      moved = {
        system = "x86_64-linux";
        extraConfig.atelier.dotfiles.claude.target = ".config/claude";
      };
      own = {
        system = "x86_64-linux";
        extraConfig.atelier.dotfiles.notes = {
          source = "/home/testuser/repos/notes";
          target = "notes";
        };
      };
      relative = {
        system = "x86_64-linux";
        extraConfig.atelier.dotfiles.nvim.source = "repos/nvim-config";
      };
      minimal = {
        system = "x86_64-linux";
        tier = "minimal";
      };
    };
  };
  cfg = name: configs.homeConfigurations.${name}.config;
  files = name: (cfg name).home.file;
  source = name: target: toString (files name).${target}.source;
  input = name: toString self.inputs.${name};
  # mkOutOfStoreSymlink names its store symlink hm_<basename of the target>.
  linkedLive = name: target: lib.hasInfix "-hm_" (builtins.baseNameOf (source name target));
  gitConfig = name: (cfg name).xdg.configFile."git/config".text;
in
{
  dotfiles = mkEvalCheck "dotfiles" {
    claude-defaults-to-pinned-input = source "fresh" ".claude" == input "claude-config";
    nvim-defaults-to-pinned-input = source "fresh" ".config/nvim" == input "nvim-config";
    gitalias-defaults-to-pinned-input = source "fresh" ".config/git/gitalias" == input "gitalias";
    pinned-inputs-link-without-a-live-checkout =
      !(builtins.any (n: linkedLive "fresh" n) [
        ".claude"
        ".config/nvim"
        ".config/git/gitalias"
      ]);
    local-source-links-that-path-live = linkedLive "live" ".config/nvim";
    local-source-leaves-other-entries-pinned = source "live" ".claude" == input "claude-config";
    target-moves-the-link = (files "moved") ? ".config/claude" && !(files "moved") ? ".claude";
    config-declares-its-own-entry = linkedLive "own" "notes";
    relative-source-is-rejected = !(builtins.tryEval (source "relative" ".config/nvim")).success;
    gitalias-include-follows-its-target = lib.hasInfix "/.config/git/gitalias/gitalias.txt" (
      gitConfig "fresh"
    );
    tool-feature-owns-its-entry = !(files "minimal" ? ".claude") && !(files "minimal" ? ".config/nvim");
    git-still-links-gitalias-without-features = files "minimal" ? ".config/git/gitalias";
  };
}
