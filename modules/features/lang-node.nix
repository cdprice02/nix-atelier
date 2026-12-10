{ mkFeature, ... }:
mkFeature {
  description = "Node.js, fnm and bun";
  home =
    {
      pkgs,
      lib,
      user,
      atelierLib,
      ...
    }:
    let
      inherit (atelierLib) failures;
    in
    {
      home.packages = with pkgs; [
        # Node ecosystem. fnm switches versions per project.
        nodejs
        pnpm
        fnm
        bun
      ];

      # fnm shell init: appended after core shell config. fnm is excluded from
      # the static toolInit mechanism (see shell-tools.nix): its `env` output
      # embeds a per-session multishell dir, so it must run per shell.
      programs = {
        zsh.initContent = lib.mkAfter ''
          eval "$(fnm env --use-on-cd)"
        '';

        bash.initExtra = lib.mkAfter ''
          eval "$(fnm env --use-on-cd)"
        '';
      };

      # fnm with no `default` alias leaves every shell's multishell link pointing
      # at a missing path, so `node` is unresolved in a fresh shell. The alias is
      # a symlink to the store node, which has the bin/ layout fnm expects.
      # Only absent or store-pointing aliases are rewritten, so a version the user
      # chose with `fnm default` survives a switch while a nodejs bump still lands.
      home.activation.fnmDefaultAlias = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        _fnm_aliases="''${FNM_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/fnm}/aliases"
        _fnm_default="$_fnm_aliases/default"
        case "$(readlink "$_fnm_default" 2>/dev/null)" in
          ""|/nix/store/*)
            # darwin-rebuild switch runs as root; ~/.local/share must stay user-owned.
            if [ "$(id -u)" -eq 0 ]; then
              _fnm_as() { /usr/bin/sudo -u ${user.username} env HOME="$HOME" "$@"; }
            else
              _fnm_as() { "$@"; }
            fi
            if [ ! -e "$_fnm_default" ] || [ -L "$_fnm_default" ]; then
              { $DRY_RUN_CMD _fnm_as mkdir -p "$_fnm_aliases" \
                && $DRY_RUN_CMD _fnm_as ln -sfn ${pkgs.nodejs} "$_fnm_default"; } || {
                ${failures.record {
                  step = "fnm default alias";
                  detail = "switch again to retry";
                }}
              }
            fi
            ;;
        esac
      '';
    };
}
