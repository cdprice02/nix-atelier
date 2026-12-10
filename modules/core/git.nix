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
  # GitHub attributes commits from either noreply form to the account, so
  # this costs nothing and is strictly better than a real address by default.
  # Falls back to user.email when the identity has no github block at all
  # (e.g. the nmt test fixture). user.email itself stays required regardless:
  # it's still where sshKey is derived from (see flake.nix).
  gitEmail =
    if !(user ? github) then
      user.email
    else if user.github ? id then
      "${toString user.github.id}+${user.github.user}@users.noreply.github.com"
    else
      "${user.github.user}@users.noreply.github.com";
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
        ".config/secrets/"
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
