# Name -> module path registry for the named features tiers/profiles can pull
# in (see the `tiers` binding and mkProfile in flake.nix: `minimal = []`,
# `full = builtins.attrNames features`). core/env aren't listed here: they're
# always-on, not selectable features.
#
# A value is either a bare path (the common case, no platform constraint) or
# an attrset { module = <path>; unsupported = [ "<system>" ... ]; optIn = bool; }.
# `unsupported` names systems a feature cannot build on: mkProfile drops it
# there and warns once at evaluation; `features.exclude` in a mkConfigs call
# silences the warning. `optIn = true` keeps a feature out of `full`, so only
# `features.extra` selects it. `system = { darwin = <path>; nixos = <path>; }`
# adds a nix-darwin / NixOS module for what Home Manager cannot do; a kind
# left out gets nothing. `gui = { linux = <path>; }` adds a Home Manager
# module only to Linux configs that have a GUI; darwin GUI parts are the
# system half's casks, since every darwin config has a GUI.
{
  shell-tools = ./features/shell-tools.nix;
  lang-rust = ./features/lang-rust.nix;
  lang-node = ./features/lang-node.nix;
  lang-python = ./features/lang-python.nix;
  cloud = ./features/cloud.nix;
  claude = ./features/claude.nix;
  k8s = ./features/k8s.nix;
  tmux = ./features/tmux.nix;
  neovim = ./features/neovim.nix;
  git-tools = ./features/git-tools.nix;
  nix-tools = ./features/nix-tools.nix;
  data = ./features/data.nix;
  qmk = ./features/qmk.nix;
  # The daemon needs root, so the real work is the system half: the
  # `tailscale-app` cask on darwin, services.tailscale on NixOS. A
  # standalone Home Manager config has nothing to run it with, so its module
  # is a declared no-op. Excluded per config with `features.exclude`.
  tailscale = {
    module = ./features/tailscale.nix;
    system = {
      darwin = ../system/features/tailscale-darwin.nix;
      nixos = ../system/features/tailscale-nixos.nix;
    };
  };
  # The CLI everywhere; the desktop app only with a GUI: the Linux package
  # through `gui`, the darwin cask through the system half.
  bitwarden = {
    module = ./features/bitwarden.nix;
    gui.linux = ./features/bitwarden-gui-linux.nix;
    system.darwin = ../system/features/bitwarden-darwin.nix;
  };
  # Opt-in: a weekly-moving input and a 64 to 103 MB index download per
  # update.
  nix-index = {
    module = ./features/nix-index.nix;
    optIn = true;
  };
}
