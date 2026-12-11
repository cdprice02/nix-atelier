{
  config,
  lib,
  pkgs,
  atelierLib,
  ...
}:
let
  inherit (atelierLib) browsers;
  system = pkgs.stdenv.hostPlatform.system;
  choice = config.atelier.gui.defaultBrowser;
  valid = browsers.namesFor "darwin" system;
in
{
  imports = [ ./gui.nix ];

  # The darwin system adapter (system/darwin-browser.nix) reads the choice
  # from here and installs the cask.
  atelier.gui.defaultBrowser = lib.mkDefault (browsers.defaultFor "darwin" system);
  assertions = [
    {
      assertion = builtins.elem choice valid;
      message = "atelier.gui.defaultBrowser = \"${choice}\" is not available on darwin; use ${browsers.orList valid}.";
    }
  ];

  home = {
    # Cmd/Option+arrow keybindings using TOML \uXXXX escapes (literal control
    # bytes are invalid TOML). Identities:
    #   Cmd+Left  -> \u0001 (Ctrl-A) = readline beginning-of-line
    #   Cmd+Right -> \u0005 (Ctrl-E) = readline end-of-line
    #   Cmd+Back  -> \u0015 (Ctrl-U) = readline kill-to-beginning-of-line
    #   Opt+Left  -> \u001bb (ESC b)  = readline backward-word
    #   Opt+Right -> \u001bf (ESC f)  = readline forward-word
    file.".config/alacritty/keybindings.toml".text = ''
      [[keyboard.bindings]]
      key = "Left"
      mods = "Command"
      chars = "\u0001"

      [[keyboard.bindings]]
      key = "Right"
      mods = "Command"
      chars = "\u0005"

      [[keyboard.bindings]]
      key = "Back"
      mods = "Command"
      chars = "\u0015"

      [[keyboard.bindings]]
      key = "Left"
      mods = "Option"
      chars = "\u001bb"

      [[keyboard.bindings]]
      key = "Right"
      mods = "Option"
      chars = "\u001bf"
    '';
  };

  programs = {
    alacritty.settings = {
      window = {
        decorations = "buttonless";
        option_as_alt = "Both";
      };
      general.import = [
        "~/.config/alacritty/keybindings.toml"
      ];
    };
    git.settings = {
      credential.helper = lib.mkForce "osxkeychain";
    };
  };
}
