{
  config,
  lib,
  pkgs,
  user,
  atelierLib,
  ...
}:
let
  inherit (atelierLib) failures;
in
{
  # The browser, cask and default-handler setup assume a desktop. Asserting
  # here fails with this message instead of a missing-option error from them.
  assertions = [
    {
      assertion = config.home-manager.users.${user.username}.atelier.gui.enable;
      message = "A darwin Config needs atelier.gui.enable = true: a headless Mac is not supported.";
    }
  ];

  # Late enough to follow the Home Manager activation and every step a
  # feature or consumer module adds to postActivation, so one report covers
  # the whole system script.
  system.activationScripts.postActivation.text = lib.mkOrder 2000 failures.report;

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Runs from the system launchd as root so it expires every profile's
  # generations, not just the invoking user's; each Home Manager switch
  # otherwise leaves a generation, and its closure, pinned forever.
  nix.gc = {
    automatic = true;
    interval = {
      Weekday = 0;
      Hour = 3;
      Minute = 15;
    };
    options = "--delete-older-than 14d";
  };

  # Hard-links identical store files; most useful on small SSDs.
  nix.optimise.automatic = true;

  # Define user for Home Manager compatibility
  users.users.${user.username} = {
    name = user.username;
    home = "/Users/${user.username}";
    description = user.username;
  };

  programs.zsh.enable = true;

  # Stealth mode drops unsolicited probes (ICMP pings, closed-port replies)
  # instead of answering them; the default firewall posture on every darwin
  # config.
  networking.applicationFirewall = {
    enable = true;
    enableStealthMode = true;
  };

  # macOS ships no `timeout`, and Claude Code shells out to it often. The
  # Homebrew coreutils formula installs it only as `gtimeout` (the unprefixed
  # names live in libexec/gnubin, which would shadow every BSD tool if put on
  # PATH), so expose just this one command. The aisk/tap `timeout` formula was
  # rejected: it is a source-built Haskell binary.
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "timeout" ''exec gtimeout "$@"'')
  ];

  # Enable TouchID for sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  # Installs Homebrew from a pinned source, so a new Mac needs no manual
  # Homebrew step. autoMigrate lets it take over a hand-installed Homebrew
  # (it replaces the Homebrew repository but keeps installed packages)
  # instead of refusing to activate.
  nix-homebrew = {
    enable = true;
    user = user.username;
    autoMigrate = true;
  };

  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      # Removing a formula or cask from the lists below uninstalls it.
      cleanup = "uninstall";
    };
    brews = [
      "coreutils"
    ];
  };

  system = {
    primaryUser = user.username;

    defaults = {
      NSGlobalDomain.AppleShowAllExtensions = true;
      finder = {
        AppleShowAllExtensions = true;
        ShowPathbar = true;
      };
      trackpad = {
        Clicking = true;
        TrackpadRightClick = true;
      };
    };

    stateVersion = lib.mkDefault (
      throw "system.stateVersion is not set: set it in this Config's systemModules (nix-darwin's current value is 6)"
    );
  };
}
