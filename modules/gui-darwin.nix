{
  config,
  lib,
  options,
  ...
}:
let
  compat = import ./lib/hm-compat.nix { inherit lib options; };
in
{
  imports = [ ./gui.nix ];

  # The darwin system adapter (system/darwin-browser.nix) reads the choice
  # from here and installs the cask.
  atelier.gui.defaultBrowser = lib.mkDefault "duckduckgo";
  assertions = [
    {
      assertion = builtins.elem config.atelier.gui.defaultBrowser [
        "duckduckgo"
        "chrome"
        "firefox"
        "safari"
      ];
      message = "atelier.gui.defaultBrowser = \"${config.atelier.gui.defaultBrowser}\" is not available on darwin; use duckduckgo, chrome, firefox or safari.";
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
    git = compat.gitConfig {
      credential.helper = lib.mkForce "osxkeychain";
    };
  };
}
