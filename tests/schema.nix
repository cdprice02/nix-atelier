# flakeModules.default as a consumer meets it: the typed schema and per-kind
# dispatch, identity and shared-module rules, per-Config overrides, and the
# rule that every atelier.* option documents itself. Pure eval: no config is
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

  # Identity and shared modules: only the specialArg and a module option are
  # read, so no Config is built.
  rules = mkFixture {
    sharedModules = [ { atelier.features.k8s.enable = true; } ];
    sharedSystemModules = [ { networking.hostName = "shared"; } ];
    configs = {
      home.plain.system = "x86_64-linux";
      home.renamed = {
        system = "x86_64-linux";
        identity.username = "other";
      };
      darwin.plain.system = "aarch64-darwin";
      darwin.renamed = {
        system = "aarch64-darwin";
        identity.name = "Other Name";
        systemModules = [ { networking.computerName = "own"; } ];
      };
    };
  };
  homeOf = name: rules.homeConfigurations.${name}.config;
  darwinOf = name: rules.darwinConfigurations.${name}.config;
  hmOf = name: (darwinOf name).home-manager.users.${testIdentity.username};

  # `_module.*` entries are the module system's own plumbing under each
  # submodule option, not options this repo declares.
  undescribed =
    options:
    map (d: d.name) (
      lib.filter (
        d:
        lib.hasPrefix "atelier." d.name
        && !(lib.hasInfix "._module." d.name)
        && d.description or null == null
      ) (lib.optionAttrSetToDocList options)
    );

  # Proves the detector itself: a module declaring one described and one
  # undescribed option must report exactly the latter.
  probe =
    (lib.evalModules {
      modules = [
        {
          options.atelier.described = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "present";
          };
          options.atelier.bare = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
        }
      ];
    }).options;

  # atelier.nix takes the tier names as a module argument, so evaluating it
  # alone with made-up names accepts exactly those.
  tierWith =
    tier:
    (builtins.tryEval
      (lib.evalModules {
        modules = [
          ../modules/atelier.nix
          {
            _module.args.tierNames = [ "alpha" ];
            atelier.tier = tier;
          }
        ];
      }).config.atelier.tier
    ).success;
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

  flake-module-rules = mkEvalCheck "flake-module-rules" {
    identity-flake-level = (homeOf "plain").home.username == testIdentity.username;
    identity-config-override = (homeOf "renamed").home.username == "other";
    identity-override-field = (hmOf "renamed").programs.git.settings.user.name == "Other Name";
    identity-override-stays-local = (hmOf "plain").programs.git.settings.user.name == testIdentity.name;
    shared-modules-apply = lib.all (name: (homeOf name).atelier.features.k8s.enable) [
      "plain"
      "renamed"
    ];
    shared-modules-reach-darwin-home = (hmOf "plain").atelier.features.k8s.enable;
    shared-system-modules-apply = (darwinOf "plain").networking.hostName == "shared";
    system-modules-add-to-shared = (darwinOf "renamed").networking.computerName == "own";
    gui-defaults-on-darwin = (hmOf "plain").atelier.gui.enable;
    gui-defaults-off-on-home = !(homeOf "plain").atelier.gui.enable;
  };

  tier-names-come-from-the-module-argument = mkEvalCheck "tier-names-come-from-the-module-argument" {
    argument-names-are-accepted = tierWith "alpha";
    other-names-are-rejected = !(tierWith "full");
  };

  option-descriptions = mkEvalCheck "option-descriptions" {
    detector-flags-an-undescribed-option = undescribed probe == [ "atelier.bare" ];
    every-atelier-option-has-a-description =
      undescribed self.homeConfigurations.full-gui.options == [ ];
  };
}
