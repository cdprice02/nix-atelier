{
  config,
  lib,
  user,
  dotfileInputs,
  ...
}:
let
  # Commits use the GitHub noreply address so the real email never enters
  # public commit history: this repo, and any fork of it, is public.
  # GitHub documents the id-less form for accounts created before 2017-07-18
  # and the id form for later ones, so the id is used when the identity has
  # one. user.email stays required regardless: the SSH key name derives from it.
  gitEmail =
    if user.github.id == null then
      "${user.github.user}@users.noreply.github.com"
    else
      "${toString user.github.id}+${user.github.user}@users.noreply.github.com";
in
{
  atelier.dotfiles.gitalias = {
    source = lib.mkDefault dotfileInputs.gitalias;
    target = lib.mkDefault ".config/git/gitalias";
  };

  programs = {
    git = {
      enable = true;

      includes = [
        # Through the dotfile's link, so pointing its source at a local
        # clone changes what git reads. A string git reads at its own
        # runtime, never dereferenced by Nix.
        { path = "${config.home.homeDirectory}/${config.atelier.dotfiles.gitalias.target}/gitalias.txt"; }
      ];

      ignores = [
        ".DS_Store"
        ".AppleDouble"
        ".LSOverride"
        ".env"
        ".env.local"
        "*.env"
        ".env.*"
        "${dirOf config.atelier.features.secrets.envFile}/"
        "*.pyc"
        "__pycache__/"
        ".venv/"
        ".ipynb_checkpoints/"
        ".direnv/"
        "node_modules/"
        ".idea/"
        ".vscode/"
        "*.swp"
        "*.swo"
        "target/"
      ];

      # A Config's own module overrides the identity with lib.mkForce: this
      # sets it at the normal priority, not mkDefault.
      settings = {
        user = {
          inherit (user) name;
          email = gitEmail;
        };
        init.defaultBranch = "main";
        pull.rebase = false;
        push.default = "simple";
        push.autoSetupRemote = true;
        core.autocrlf = "input";
        # diff.tool and merge.tool are set by gui-darwin/gui-linux (where `code` is available)
        # credential.helper intentionally absent: set by gui-darwin or gui-linux
      };
    };

    # delta's `enable` pulls in the delta package itself; its git wiring is a
    # separate option, set explicitly because Home Manager otherwise
    # auto-enables it at a low priority and warns.
    delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        navigate = true;
        line-numbers = true;
      };
    };
  };
}
