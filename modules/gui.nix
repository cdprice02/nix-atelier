# The GUI settings every desktop shares. gui-linux.nix and gui-darwin.nix
# import this and add only what differs by OS: the git credential helper,
# window decorations, and the browser adapter.
{
  pkgs,
  lib,
  ...
}:
{
  options.atelier.gui.defaultBrowser = lib.mkOption {
    type = lib.types.enum [
      "chrome"
      "chromium"
      "duckduckgo"
      "firefox"
      "safari"
    ];
    description = ''
      Browser that opens http and https links. The OS file sets the default and
      allows a subset: on darwin `duckduckgo` (default), `chrome`, `firefox`,
      `safari`; on Linux `chrome` (x86_64 only, the default there) and
      `chromium` (the default elsewhere). A value the OS cannot install fails
      evaluation. Chrome, or chromium where Chrome is not built, is installed
      whichever is chosen. On darwin the choice is applied at activation, and
      macOS shows a confirmation dialog only when the default actually changes.
    '';
  };

  config = {
    home.packages = with pkgs; [
      obsidian
      # Fira Code lives here rather than in shell-tools: a font only matters
      # where a terminal renders it, which is a GUI machine. A headless box
      # (an SSH-only server, a WSL instance whose terminal is Windows-side)
      # never draws a glyph with it, so it is pure closure weight there.
      fira-code
      nerd-fonts.fira-code
    ];

    programs = {
      vscode.enable = true;

      git.settings = {
        diff.tool = "vscode";
        merge.tool = "vscode";
        difftool."vscode".cmd = "code --wait --diff $LOCAL $REMOTE";
        mergetool."vscode".cmd = "code --wait $MERGED";
      };

      alacritty = {
        enable = true;
        # Home Manager resolves this against pkgs.alacritty-theme (hardcoded
        # in the module, not itself configurable) and imports it.
        theme = "rose_pine";
        settings = {
          # Overrides layered on top of the imported theme (a local `colors` table
          # always wins over an imported one for any key both define): rose_pine's
          # own background reads as too purple-tinted at normal contrast on this
          # setup. background is the darkest tier; selection.background is the
          # lighter tier shown for selected text, matching rose_pine's own
          # base/overlay convention rather than picking arbitrary values.
          colors = {
            primary.background = "#1a1921";
            selection.background = "#1e1d25";
          };
          # Opaque: translucency lowers text contrast against whatever sits
          # behind the window, an accessibility cost for no functional gain.
          # Maximized rather than Fullscreen, which on macOS opens its own Space.
          window = {
            opacity = 1.0;
            startup_mode = "Maximized";
          };
          font = {
            size = 14;
            # The Nerd Font, so file-type icons (oil, devicons) render from the
            # configured font instead of an OS fallback; Mono keeps each icon one
            # cell wide so icon columns stay aligned.
            normal.family = "FiraCode Nerd Font Mono";
          };
          # history and clipboard match the tmux feature (historyLimit,
          # set-clipboard), so scrollback and copy behave the same in and out of
          # tmux.
          scrolling.history = 50000;
          selection.save_to_clipboard = true;
          mouse.hide_when_typing = true;
          cursor.style = {
            shape = "Block";
            blinking = "Never";
          };
        };
      };
    };
  };
}
