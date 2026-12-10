{ mkFeature, lib, ... }:
mkFeature {
  description = "Claude Code and its config";
  options =
    { dotfileInputs, ... }:
    {
      configSource = lib.mkOption {
        type = lib.types.pathWith { absolute = true; };
        default = dotfileInputs.claude;
        defaultText = lib.literalMD "the pinned `claude-config` flake input";
        description = "The claude-config tree linked at `~/.claude`, with the pinned skills input composed beside it so its relative `skills/` links resolve. Swap it for your own repo and keep the skills; set `atelier.dotfiles.claude.source` instead to link a live clone with no composition.";
      };
      obsidianVault = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/home/me/notes";
        description = "Absolute path to the Obsidian vault, exported as OBSIDIAN_VAULT for Claude Code's vault skill. null (the default) leaves it unset.";
      };
    };
  # macOS ships no `timeout`, and Claude Code shells out to it often. The
  # Homebrew coreutils formula installs it only as `gtimeout` (the unprefixed
  # names live in libexec/gnubin, which would shadow every BSD tool if put on
  # PATH), so expose just this one command. The aisk/tap `timeout` formula is
  # a source-built Haskell binary.
  darwin =
    { config, ... }:
    {
      homebrew.brews = [ "coreutils" ];
      environment.systemPackages = [
        (config.nixpkgs.pkgs.writeShellScriptBin "timeout" ''exec gtimeout "$@"'')
      ];
    };
  home =
    {
      cfg,
      lib,
      pkgs,
      dotfileInputs,
      ...
    }:
    let
      # claude-config's skills/ entries are relative links into
      # ../../skills/skills/<bucket>/<name>, written for a checkout where the
      # skills repo sits beside it. Copying (not linking) both under one root
      # keeps that geometry in the store. The links are then made absolute:
      # Home Manager re-creates each file under ~/.claude as its own link, and a
      # relative one would resolve from there instead.
      claudeWithSkills =
        pkgs.runCommand "claude-config"
          {
            claude = cfg.configSource;
            inherit (dotfileInputs) skills;
          }
          ''
            mkdir -p $out
            cp -rP --no-preserve=mode "$claude" $out/claude
            cp -rP --no-preserve=mode "$skills" $out/skills
            find $out/claude -type l | while read -r link; do
              target=$(readlink "$link")
              case $target in
                /*) ;;
                *) ln -sfn "$(realpath -m "$(dirname "$link")/$target")" "$link" ;;
              esac
            done
          '';
    in
    {
      # Exported from Nix rather than settings.json's env block, which cannot
      # expand $HOME and differs per machine anyway.
      home.sessionVariables = lib.mkIf (cfg.obsidianVault != null) {
        OBSIDIAN_VAULT = cfg.obsidianVault;
      };

      atelier.dotfiles.claude = {
        source = lib.mkDefault "${claudeWithSkills}/claude";
        target = lib.mkDefault ".claude";
      };

      # claude-code via its own native installer, not npm or nixpkgs: it ships
      # multiple releases a week and self-updates in place (`claude update`);
      # Nix's rebuild-to-update cycle can't keep pace, and nixpkgs's packaged
      # version lags too. Installs to ~/.local/bin/claude, already on PATH via
      # env.nix's XDG_BIN_HOME. The installer URL is not versioned, so there is
      # no sha256 to pin.
      #
      # Runs after linkGeneration, not writeBoundary: on a genuinely fresh
      # machine the installer's first-run setup creates ~/.claude as a real
      # directory, and the claude dotfile above wants that same path as its
      # symlink target. linkGeneration (home-manager's phase that materializes
      # home.file) only runs after every writeBoundary-anchored script, so at
      # writeBoundary the installer would always win the race and leave the link
      # nothing to do but fail with "cannot overwrite directory". After
      # linkGeneration the symlink exists first and the installer finds it in
      # place.
      atelier.nativeInstallers = [
        {
          binary = "claude";
          url = "https://claude.ai/install.sh";
          after = [ "linkGeneration" ];
        }
      ];
    };
}
