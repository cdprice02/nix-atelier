# The flake module's typed schema and per-kind dispatch. Pure eval: no config is
# built, only its option values are read.
{
  lib,
  self,
  mkEvalCheck,
  mkFixture,
  featuresOff,
  testIdentity,
  ...
}:
let
  # The module's own option set, evaluated beside a stub of the `flake`
  # option it writes to, so a bad field fails on its own without a whole
  # flake-parts evaluation. builtins.deepSeq forces the whole option tree: the
  # module system's "option does not exist" check fires when a submodule's
  # fields resolve, not when its container's key set does.
  evalSucceeds =
    configs:
    (builtins.tryEval (
      builtins.deepSeq
        (lib.evalModules {
          modules = [
            self.flakeModules.default
            { options.flake = lib.mkOption { type = lib.types.lazyAttrsOf lib.types.raw; }; }
            {
              atelier = {
                identity = testIdentity;
                inherit configs;
              };
            }
          ];
        }).config.atelier
        true
    )).success;

  dispatched = mkFixture {
    configs.home.test.system = "x86_64-linux";
    configs.darwin.test.system = "aarch64-darwin";
  };

  perConfigFeatures = mkFixture {
    configs.home.with-tmux.system = "x86_64-linux";
    configs.home.without-tmux = {
      system = "x86_64-linux";
      modules = [ (featuresOff [ "tmux" ]) ];
    };
  };

  perConfigUsername = mkFixture {
    configs.home.default-user.system = "x86_64-linux";
    configs.home.other-user = {
      system = "x86_64-linux";
      identity.username = "keeper";
    };
    configs.darwin.other-user = {
      system = "aarch64-darwin";
      identity.username = "keeper";
    };
  };
  usernameOverride = perConfigUsername.homeConfigurations.other-user.config.home;
  usernameDefault = perConfigUsername.homeConfigurations.default-user.config.home;
  usernameDarwin = perConfigUsername.darwinConfigurations.other-user.config;

  systemFixture = mkFixture {
    configs.darwin.with-system = {
      system = "aarch64-darwin";
      systemModules = [
        {
          homebrew.casks = [ "firefox" ];
          system.defaults.dock.tilesize = 64;
          networking.hostName = "consumer-host";
        }
      ];
    };
    configs.darwin.without-system.system = "aarch64-darwin";
    configs.darwin.no-claude = {
      system = "aarch64-darwin";
      modules = [ { atelier.features.claude.enable = false; } ];
    };
  };
  withSystem = systemFixture.darwinConfigurations.with-system.config;
  withoutSystem = systemFixture.darwinConfigurations.without-system.config;
  noClaude = systemFixture.darwinConfigurations.no-claude.config;
  hasTimeoutShim = cfg: builtins.any (p: (p.name or "") == "timeout") cfg.environment.systemPackages;
  brewNames = cfg: map (b: b.name) cfg.homebrew.brews;
  caskNames = cfg: map (c: c.name) cfg.homebrew.casks;
in
{
  config-schema = mkEvalCheck "config-schema" {
    dispatch-home = builtins.attrNames dispatched.homeConfigurations == [ "test" ];
    dispatch-darwin = builtins.attrNames dispatched.darwinConfigurations == [ "test" ];
    dispatch-nixos-empty = dispatched.nixosConfigurations == { };
    # A misspelled field must be rejected rather than silently ignored.
    typo-rejected =
      !evalSucceeds {
        home.test = {
          system = "x86_64-linux";
          systemm = "x86_64-linux";
        };
      };
    # hardwareModule is a nixos-only field: the kind split must keep it off darwin.
    cross-kind-rejected =
      !evalSucceeds {
        darwin.test = {
          system = "aarch64-darwin";
          hardwareModule = { };
        };
      };
  };

  # Feature switches and module fields set on one Config, not on its siblings.
  config-features = mkEvalCheck "config-features" {
    keeps-tmux-by-default = perConfigFeatures.homeConfigurations.with-tmux.config.programs.tmux.enable;
    tmux-disabled-in-its-own-config =
      !perConfigFeatures.homeConfigurations.without-tmux.config.programs.tmux.enable;
    # systemModules only extends darwin/nixos, so a home entry setting it
    # must be a schema error, not accepted and ignored.
    home-rejects-system-modules =
      !evalSucceeds {
        home.test = {
          system = "x86_64-linux";
          systemModules = [ { } ];
        };
      };
    # Keeps the rejection above from passing by rejecting the field everywhere.
    darwin-accepts-system-modules = evalSucceeds {
      darwin.test = {
        system = "aarch64-darwin";
        systemModules = [ { } ];
      };
    };
  };

  config-username = mkEvalCheck "config-username" {
    override-username = usernameOverride.username == "keeper";
    override-home-directory = usernameOverride.homeDirectory == "/home/keeper";
    sibling-keeps-identity-username = usernameDefault.username == "testuser";
    sibling-keeps-identity-home-directory = usernameDefault.homeDirectory == "/home/testuser";
    darwin-hm-user = builtins.attrNames usernameDarwin.home-manager.users == [ "keeper" ];
    darwin-system-user-home = usernameDarwin.users.users.keeper.home == "/Users/keeper";
    darwin-primary-user = usernameDarwin.system.primaryUser == "keeper";
  };

  # systemModules entries are nix-darwin modules merged after system/darwin.nix: it
  # adds to the framework's brews and defaults rather than replacing them.
  config-darwin-system = mkEvalCheck "config-darwin-system" {
    cask-added = builtins.elem "firefox" (caskNames withSystem);
    claude-brings-coreutils = builtins.elem "coreutils" (brewNames withSystem);
    claude-brings-the-timeout-shim = hasTimeoutShim withSystem;
    no-claude-no-coreutils = !(builtins.elem "coreutils" (brewNames noClaude));
    no-claude-no-timeout-shim = !(hasTimeoutShim noClaude);
    framework-default-kept = withSystem.system.defaults.trackpad.Clicking;
    default-overridden = withSystem.system.defaults.dock.tilesize == 64;
    host-name-set = withSystem.networking.hostName == "consumer-host";
    unset-entry-has-no-cask = !(builtins.elem "firefox" (caskNames withoutSystem));
    unset-entry-keeps-framework-default = withoutSystem.system.defaults.trackpad.Clicking;
    unset-entry-leaves-override-unset = withoutSystem.system.defaults.dock.tilesize == null;
  };
}
