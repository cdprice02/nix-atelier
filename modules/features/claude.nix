{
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
  claudeWithSkills = pkgs.runCommand "claude-config" { inherit (dotfileInputs) claude skills; } ''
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
}
