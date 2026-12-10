{ pkgs, ... }:
{
  # Runtime-tool PATH and writable install prefixes (cargo/npm/uv/bun/pixi)
  # live in modules/env.nix, imported alongside this module for every Config.
  home.packages = with pkgs; [
    # Home Manager: needed for setup on every Config
    pkgs.home-manager

    # just: task runner / discoverability layer (`just --list` shows all commands)
    # nh: what `just switch` calls instead of raw darwin-rebuild or
    # home-manager, so it must be on every Config's PATH before the first
    # nh-based switch runs, the same bootstrap requirement as just itself.
    # It lives here rather than in a feature a Config could switch off.
    just
    nh

    # core is what any machine wants; shell-tools is the interactive
    # comfort layer. These have genuine bootstrap/scripting/ops value
    # independent of an interactive session: a headless `minimal`
    # machine wants them exactly as much as a daily driver does. The
    # nicer-but-optional layer (ripgrep/fd/bat/eza/lazygit/btop/
    # fastfetch, zoxide/fzf/direnv) lives in the shell-tools feature
    # instead, which `minimal` doesn't pull in.
    jq
    # The Go yq (mikefarah), not the Python jq wrapper: `yq '.a.b' file`
    # reads yaml, json and toml alike, so scripts and agents have one
    # structured-data parser to reach for beside jq.
    yq-go
    git-lfs
    wget
    rsync
    tree
    ncdu
    htop

    # Secrets: sops/age for the opt-in sops-nix secrets management
    # (modules/features/secrets.nix; the age private key itself is placed
    # manually, not retrieved automatically: see that module's own
    # comment for why).
    sops
    age
  ];
}
