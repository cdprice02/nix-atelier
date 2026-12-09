# lib.mkConfigs's typed schema and per-kind dispatch. Pure eval: no config is
# built, only its option values are read.
{
  mkEvalCheck,
  mkConfigsLib,
  testIdentity,
  ...
}:
let
  # builtins.deepSeq forces the whole config tree: the module system's
  # "option does not exist" check fires when a submodule's fields resolve,
  # not when its container's key set does.
  evalSucceeds =
    configs:
    (builtins.tryEval (
      builtins.deepSeq (mkConfigsLib.evalConfig {
        identity = testIdentity;
        inherit configs;
      }) true
    )).success;

  dispatched = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.home.test.system = "x86_64-linux";
    configs.darwin.test.system = "aarch64-darwin";
  };

  perConfigFeatures = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.home.with-tmux.system = "x86_64-linux";
    configs.home.without-tmux = {
      system = "x86_64-linux";
      features.exclude = [ "tmux" ];
    };
  };

  perConfigUsername = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.home.default-user.system = "x86_64-linux";
    configs.home.other-user = {
      system = "x86_64-linux";
      username = "keeper";
    };
    configs.darwin.other-user = {
      system = "aarch64-darwin";
      username = "keeper";
    };
  };
  usernameOverride = perConfigUsername.homeConfigurations.other-user.config.home;
  usernameDefault = perConfigUsername.homeConfigurations.default-user.config.home;
  usernameDarwin = perConfigUsername.darwinConfigurations.other-user.config;

  systemConfigs = mkConfigsLib.mkConfigs {
    identity = testIdentity;
    configs.darwin.with-system = {
      system = "aarch64-darwin";
      systemConfig = {
        homebrew.casks = [ "firefox" ];
        system.defaults.dock.tilesize = 64;
        networking.hostName = "consumer-host";
      };
    };
    configs.darwin.without-system.system = "aarch64-darwin";
  };
  withSystem = systemConfigs.darwinConfigurations.with-system.config;
  withoutSystem = systemConfigs.darwinConfigurations.without-system.config;
  caskNames = cfg: map (c: c.name) cfg.homebrew.casks;
in
{
  mkconfigs-schema = mkEvalCheck "mkconfigs-schema" {
    dispatch-home = builtins.attrNames dispatched.homeConfigurations == [ "test" ];
    dispatch-darwin = builtins.attrNames dispatched.darwinConfigurations == [ "test" ];
    dispatch-nixos-empty = dispatched.nixosConfigurations == { };
    # A misspelled field must be rejected rather than silently ignored.
    typo-rejected =
      !evalSucceeds {
        home.test = {
          system = "x86_64-linux";
          tierr = "full";
        };
      };
    # tier is a home-only field: the kind split must keep it off darwin.
    cross-kind-rejected =
      !evalSucceeds {
        darwin.test = {
          system = "aarch64-darwin";
          tier = "full";
        };
      };
  };

  mkconfigs-per-config-features = mkEvalCheck "mkconfigs-per-config-features" {
    keeps-tmux-by-default = perConfigFeatures.homeConfigurations.with-tmux.config.programs.tmux.enable;
    excludes-tmux-per-config =
      !perConfigFeatures.homeConfigurations.without-tmux.config.programs.tmux.enable;
    # extraSystemModulePaths only extends darwin/nixos, so a home entry
    # setting it must be a schema error, not accepted and ignored.
    home-rejects-system-paths =
      !evalSucceeds {
        home.test = {
          system = "x86_64-linux";
          features.extraSystemModulePaths = [ "/does/not/exist.nix" ];
        };
      };
    # Keeps the rejection above from passing by rejecting the field everywhere.
    darwin-accepts-system-paths = evalSucceeds {
      darwin.test = {
        system = "aarch64-darwin";
        features.extraSystemModulePaths = [ "/does/not/exist.nix" ];
      };
    };
  };

  mkconfigs-per-config-username = mkEvalCheck "mkconfigs-per-config-username" {
    override-username = usernameOverride.username == "keeper";
    override-home-directory = usernameOverride.homeDirectory == "/home/keeper";
    sibling-keeps-identity-username = usernameDefault.username == "testuser";
    sibling-keeps-identity-home-directory = usernameDefault.homeDirectory == "/home/testuser";
    darwin-hm-user = builtins.attrNames usernameDarwin.home-manager.users == [ "keeper" ];
    darwin-system-user-home = usernameDarwin.users.users.keeper.home == "/Users/keeper";
    darwin-primary-user = usernameDarwin.system.primaryUser == "keeper";
  };

  # systemConfig is a nix-darwin module merged after system/darwin.nix: it
  # adds to the framework's brews and defaults rather than replacing them.
  mkconfigs-darwin-system-config = mkEvalCheck "mkconfigs-darwin-system-config" {
    cask-added = builtins.elem "firefox" (caskNames withSystem);
    brews-kept = builtins.elem "coreutils" (map (b: b.name) withSystem.homebrew.brews);
    framework-default-kept = withSystem.system.defaults.trackpad.Clicking;
    default-overridden = withSystem.system.defaults.dock.tilesize == 64;
    host-name-set = withSystem.networking.hostName == "consumer-host";
    unset-entry-has-no-cask = !(builtins.elem "firefox" (caskNames withoutSystem));
    unset-entry-keeps-framework-default = withoutSystem.system.defaults.trackpad.Clicking;
    unset-entry-leaves-override-unset = withoutSystem.system.defaults.dock.tilesize == null;
  };
}
