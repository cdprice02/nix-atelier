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
        description = "The claude-config tree linked at `~/.claude`, with the pinned skills input linked into its `skills/` directory by name (the engineering, productivity and atelier buckets, flat). A `skills/<name>` the tree provides itself wins over the input's, and its relative links into a sibling skills checkout are resolved into the store. Swap it for your own repo and keep the skills; set `atelier.dotfiles.claude.source` instead to link a live clone with no composition.";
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
      # The pinned skills input is linked directly, never copied. claude-config
      # may still carry skills/<name> entries written as relative links into a
      # sibling checkout (../../skills/skills/<bucket>/<name>): a stand-in
      # sibling link beside the copy lets realpath resolve each one into the
      # store, and the result is made absolute because Home Manager re-creates
      # each file under ~/.claude as its own link, which would resolve a
      # relative one from there instead. Every skill of the buckets below that
      # claude-config does not already provide is then linked flat by name;
      # visibility stays in claude-config's skillOverrides.
      claudeWithSkills =
        pkgs.runCommand "claude-config"
          {
            claude = cfg.configSource;
            inherit (dotfileInputs) skills;
          }
          ''
            mkdir -p $out
            cp -rP --no-preserve=mode "$claude" $out/claude
            ln -s "$skills" $out/skills
            find $out/claude -type l | while read -r link; do
              target=$(readlink "$link")
              case $target in
                /*) ;;
                *) ln -sfn "$(realpath -m "$(dirname "$link")/$target")" "$link" ;;
              esac
            done
            rm $out/skills
            for bucket in engineering productivity atelier; do
              for dir in "$skills/skills/$bucket"/*/; do
                [ -f "$dir/SKILL.md" ] || continue
                name=$(basename "$dir")
                mkdir -p $out/claude/skills
                [ -e "$out/claude/skills/$name" ] || [ -L "$out/claude/skills/$name" ] ||
                  ln -s "''${dir%/}" "$out/claude/skills/$name"
              done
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
