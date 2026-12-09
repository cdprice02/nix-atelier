{
  config,
  options,
  lib,
  user,
  ...
}:
let
  compat = import ../lib/hm-compat.nix { inherit lib options; };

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
  atelier.doctor.checkoutLinks.gitalias = "${config.atelier.checkoutPath}/config/git/gitalias/gitalias.txt";

  # lib.mkMerge, not `//`: the compat helpers below return *nested* fragments
  # (programs.git.settings.user, programs.git.delta) that overlap each other's
  # parent attributes. `//` is a shallow merge, so it would silently drop the
  # losing side of any such overlap rather than combining them. mkMerge defers
  # to the module system's own recursive merge, which also keeps mkForce
  # priorities working (a private extraModulePaths module can override this
  # identity that way, via hm-compat's gitIdentity `force` option).
  programs = lib.mkMerge [
    {
      git = lib.mkMerge [
        {
          enable = true;

          includes = [
            # self doesn't include submodule contents in the Nix store; use live
            # path instead. Just a string here, never dereferenced by Nix itself
            # (only by git, later, at its own runtime), so this needs no
            # impurity at eval time regardless, unlike extraModulePaths, which
            # really does import an out-of-store path (see modules/machine.nix).
            { path = "${config.atelier.checkoutPath}/config/git/gitalias/gitalias.txt"; }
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
        }
        (compat.gitIdentity {
          inherit (user) name;
          email = gitEmail;
        })
        (compat.gitConfig {
          init.defaultBranch = "main";
          pull.rebase = false;
          push.default = "simple";
          push.autoSetupRemote = true;
          core.autocrlf = "input";
          # diff.tool and merge.tool are set by gui-darwin/gui-linux (where `code` is available)
          # credential.helper intentionally absent: set by gui-darwin or gui-linux
        })
      ];
    }
    # delta's `enable` pulls in the delta package itself and wires it in as git's actual diff pager. Which option
    # path that lives under moved in HM master: hm-compat picks the right one,
    # and on the pinned pair it lands under programs.git, which is exactly why
    # this is a mkMerge element rather than a `//` operand.
    (compat.deltaConfig {
      navigate = true;
      line-numbers = true;
    })
  ];
}
