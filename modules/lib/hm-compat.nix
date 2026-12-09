# Option-name helpers for Home Manager's renamed options.
#
# Home Manager master renamed several options this config sets (git's
# extraConfig and userName/userEmail, git.delta, ssh matchBlocks). Each helper
# below emits the current spelling, so a module names the renamed option in
# one place. They are also the stable entry point for a consumer's own machine
# module (templates/default/machines/work.nix), which takes this file by path
# and so survives the next rename without edits of its own.
#
# Callers pass their own module arguments:
#   compat = import ../lib/hm-compat.nix {inherit lib options;};
{
  lib,
  ...
}:
{
  # ── git ─────────────────────────────────────────────────────────────────────
  # Returns a fragment to merge into `programs.git`, letting several modules
  # each contribute their own slice (base + git-tools + gui-*).
  gitConfig = cfg: { settings = cfg; };

  # `force` covers a private, machine-specific module (wired in via a
  # mkConfigs call's features.extraModulePaths) overriding core/git.nix's
  # identity, which needs mkForce since core/git.nix sets its own identity at the
  # same real priority, not mkDefault.
  gitIdentity =
    {
      name,
      email,
      force ? false,
    }:
    let
      wrap = if force then lib.mkForce else lib.id;
    in
    {
      settings.user = {
        name = wrap name;
        email = wrap email;
      };
    };

  # ── delta ───────────────────────────────────────────────────────────────────
  # Git wiring is split out into programs.delta.enableGitIntegration, which
  # Home Manager auto-enables at a low priority and warns about, so it is set
  # explicitly. Returns a fragment to merge into `programs`.
  deltaConfig = deltaOptions: {
    delta = {
      enable = true;
      enableGitIntegration = true;
      options = deltaOptions;
    };
  };

  # ── ssh ─────────────────────────────────────────────────────────────────────
  # `settings` is freeform and keyed by upstream ssh_config(5) directive names
  # (IdentityFile, IdentitiesOnly); booleans render as yes/no.
  sshBlocks = blocks: { settings = blocks; };

  # Home Manager injects a default `*` match block and warns unless this is
  # off; the explicit `*` block stays authoritative.
  sshDefaultConfigOff = {
    enableDefaultConfig = false;
  };
}
