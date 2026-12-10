# atelier.dotfiles: each entry defaults to its pinned flake input, linked
# from the store at its target; a local `source` is linked live instead;
# excluding the feature that owns an entry drops it.
{
  lib,
  self,
  mkEvalCheck,
  mkFixture,
  tier,
  ...
}:
let
  configs = mkFixture {
    configs.home = {
      fresh = {
        system = "x86_64-linux";
      };
      live = {
        system = "x86_64-linux";
        modules = [ { atelier.dotfiles.nvim.source = "/home/testuser/repos/nvim-config"; } ];
      };
      moved = {
        system = "x86_64-linux";
        modules = [ { atelier.dotfiles.claude.target = ".config/claude"; } ];
      };
      own = {
        system = "x86_64-linux";
        modules = [
          {
            atelier.dotfiles.notes = {
              source = "/home/testuser/repos/notes";
              target = "notes";
            };
          }
        ];
      };
      vault = {
        system = "x86_64-linux";
        modules = [ { atelier.features.claude.obsidianVault = "/home/testuser/notes"; } ];
      };
      relative = {
        system = "x86_64-linux";
        modules = [ { atelier.dotfiles.nvim.source = "repos/nvim-config"; } ];
      };
      minimal = {
        system = "x86_64-linux";
        modules = [ (tier "minimal") ];
      };
    };
  };
  cfg = name: configs.homeConfigurations.${name}.config;
  files = name: (cfg name).home.file;
  source = name: target: toString (files name).${target}.source;
  input = name: toString self.inputs.${name};
  # mkOutOfStoreSymlink names its store symlink hm_<basename of the target>.
  linkedLive = name: target: lib.hasInfix "-hm_" (baseNameOf (source name target));
  recursive = name: target: (files name).${target}.recursive;

  # What the old layout gave: `just link-skills` linked every skill (a
  # directory holding a SKILL.md) of these buckets of the skills repo into
  # claude-config's skills/.
  promotedSkills =
    lib.concatMap
      (
        bucket:
        let
          dir = "${self.inputs.skills}/skills/${bucket}";
        in
        lib.optionals (builtins.pathExists dir) (
          lib.filter (name: builtins.pathExists "${dir}/${name}/SKILL.md") (
            builtins.attrNames (builtins.readDir dir)
          )
        )
      )
      [
        "engineering"
        "productivity"
        "atelier"
      ];
  linkedSkills = builtins.attrNames (builtins.readDir "${self.inputs.claude-config}/skills");
  gitConfig = name: (cfg name).xdg.configFile."git/config".text;
in
{
  dotfiles = mkEvalCheck "dotfiles" {
    claude-defaults-to-pinned-input-composed-with-skills = lib.hasSuffix "-claude-config/claude" (
      source "fresh" ".claude"
    );
    nvim-defaults-to-pinned-input = source "fresh" ".config/nvim" == input "nvim-config";
    gitalias-defaults-to-pinned-input = source "fresh" ".config/git/gitalias" == input "gitalias";
    pinned-inputs-link-without-a-live-checkout =
      !(builtins.any (n: linkedLive "fresh" n) [
        ".claude"
        ".config/nvim"
        ".config/git/gitalias"
      ]);
    store-source-is-a-directory-of-per-file-links = builtins.all (n: recursive "fresh" n) [
      ".claude"
      ".config/nvim"
      ".config/git/gitalias"
    ];
    live-source-is-one-link = !(recursive "live" ".config/nvim");
    claude-links-the-skills-the-old-layout-gave =
      lib.sort lib.lessThan linkedSkills == lib.sort lib.lessThan promotedSkills;
    local-source-links-that-path-live = linkedLive "live" ".config/nvim";
    local-source-leaves-other-entries-pinned = source "live" ".claude" == source "fresh" ".claude";
    target-moves-the-link = (files "moved") ? ".config/claude" && !(files "moved") ? ".claude";
    config-declares-its-own-entry = linkedLive "own" "notes";
    relative-source-is-rejected = !(builtins.tryEval (source "relative" ".config/nvim")).success;
    vault-is-not-exported-by-default = !((cfg "fresh").home.sessionVariables ? OBSIDIAN_VAULT);
    vault-is-exported-when-set =
      (cfg "vault").home.sessionVariables.OBSIDIAN_VAULT == "/home/testuser/notes";
    gitalias-include-follows-its-target = lib.hasInfix "/.config/git/gitalias/gitalias.txt" (
      gitConfig "fresh"
    );
    tool-feature-owns-its-entry = !(files "minimal" ? ".claude") && !(files "minimal" ? ".config/nvim");
    git-still-links-gitalias-without-features = files "minimal" ? ".config/git/gitalias";
  };
}
