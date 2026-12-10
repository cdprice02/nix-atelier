# The feature contract, checked for every declaration in modules/features/ from
# one table. A new feature file is covered with no edit here; a new rule is
# one entry in `rules`.
#
# A feature is expected to: say what it is, declare its own enable option,
# change the build when enabled, change nothing when disabled again, and sit in
# exactly the tiers it declares. Unsupported systems are checked against a
# planted feature rather than a real one, so no shipped feature needs a
# throwaway `unsupported` list.
{
  lib,
  mkEvalCheck,
  mkFixture,
  tier,
  featuresOn,
  featuresOff,
  declarations,
  tiers,
  mkFeature,
  nixosHardwareStub,
  ...
}:
let
  names = builtins.attrNames declarations;

  homeSystem = "x86_64-linux";
  darwinSystem = "aarch64-darwin";

  disabled = n: { atelier.features.${n}.enable = lib.mkForce false; };

  # Every configuration the rules compare, built in one fixture.
  # `on` enables the feature alone; `off` removes it; `forcedOff` enables it
  # then overrides the enable, so nothing may leak out of the disabled gate.
  exercised = n: declarations.${n}.exercise or { };
  homeFor = n: {
    "${n}-on" = {
      system = homeSystem;
      modules = [
        (tier "minimal")
        (featuresOn [ n ])
        (exercised n)
      ];
    };
    "${n}-forced-off" = {
      system = homeSystem;
      modules = [
        (tier "minimal")
        (featuresOn [ n ])
        (exercised n)
        (disabled n)
      ];
    };
  };
  darwinFor = n: {
    "${n}-on" = {
      system = darwinSystem;
      modules = [
        (featuresOn [ n ])
        (exercised n)
      ];
    };
    "${n}-off" = {
      system = darwinSystem;
      modules = [ (featuresOff [ n ]) ];
    };
    "${n}-forced-off" = {
      system = darwinSystem;
      modules = [
        (featuresOff [ n ])
        (exercised n)
        (disabled n)
      ];
    };
  };
  nixosFor =
    n:
    lib.mapAttrs (
      _: c:
      c
      // {
        system = homeSystem;
        gui.enable = true;
        hardwareModule = nixosHardwareStub;
      }
    ) (darwinFor n);

  withSystemHalf = kind: lib.filter (n: declarations.${n}.system ? ${kind}) names;
  merged = lib.foldl' lib.recursiveUpdate { };

  configs = mkFixture {
    configs = {
      home = merged (
        map homeFor names
        ++ [
          {
            base = {
              system = homeSystem;
              modules = [ (tier "minimal") ];
            };
            tier-minimal = {
              system = homeSystem;
              modules = [ (tier "minimal") ];
            };
            tier-full = {
              system = homeSystem;
              modules = [ (tier "full") ];
            };
          }
        ]
      );
      darwin = merged (map darwinFor (withSystemHalf "darwin"));
      nixos = merged (map nixosFor (withSystemHalf "nixos"));
    };
  };

  # Cheap observables, not derivation paths: forcing a derivation path
  # instantiates every package of the whole closure, which is what made this
  # check slow. Option sets such as `services` are not scanned: they hold
  # removed options whose read aborts evaluation. A feature that changes the build changes at least one of these.
  pkgNames = ps: map (p: p.name or "?") ps;
  homeFp =
    c:
    builtins.toJSON {
      packages = pkgNames c.home.packages;
      files = lib.attrNames c.home.file;
      variables = lib.attrNames c.home.sessionVariables;
      activation = lib.attrNames c.home.activation;
      xdg = lib.attrNames c.xdg.configFile;
    };
  darwinFp =
    c:
    builtins.toJSON {
      packages = pkgNames c.environment.systemPackages;
      casks = c.homebrew.casks;
      brews = c.homebrew.brews;
      launchd = lib.attrNames c.launchd.daemons;
    };
  nixosFp =
    c:
    builtins.toJSON {
      packages = pkgNames c.environment.systemPackages;
      units = lib.attrNames c.systemd.services;
    };
  homeAt = c: homeFp configs.homeConfigurations.${c}.config;
  darwinAt = c: darwinFp configs.darwinConfigurations.${c}.config;
  nixosAt = c: nixosFp configs.nixosConfigurations.${c}.config;

  # The home, and each system half the feature has, as (off, on,
  # forced-off) observable triples.
  builds =
    n:
    [
      {
        off = homeAt "base";
        on = homeAt "${n}-on";
        forcedOff = homeAt "${n}-forced-off";
      }
    ]
    ++ lib.optional (declarations.${n}.system ? darwin) {
      off = darwinAt "${n}-off";
      on = darwinAt "${n}-on";
      forcedOff = darwinAt "${n}-forced-off";
    }
    ++ lib.optional (declarations.${n}.system ? nixos) {
      off = nixosAt "${n}-off";
      on = nixosAt "${n}-on";
      forcedOff = nixosAt "${n}-forced-off";
    };

  # name -> condition, for one feature. Each rule is one line.
  rules = n: d: {
    # `?` guards, not tryEval: a missing attribute is not a catchable throw.
    described = d ? description && builtins.isString d.description && d.description != "";
    declares-enable =
      configs.homeConfigurations."${n}-on".config.atelier.features ? ${n}
      && configs.homeConfigurations."${n}-on".config.atelier.features.${n} ? enable
      && builtins.isBool configs.homeConfigurations."${n}-on".config.atelier.features.${n}.enable;
    enable-changes-the-build = lib.any (b: b.on != b.off) (builds n);
    disable-removes-the-change = lib.all (b: b.forcedOff == b.off) (builds n);
  };

  enabledIn =
    tier:
    let
      features = configs.homeConfigurations."tier-${tier}".config.atelier.features;
    in
    lib.filter (n: features ? ${n} && features.${n} ? enable && features.${n}.enable) names;
  tierRules = lib.mapAttrs' (
    tier: declared:
    lib.nameValuePair "tier-${tier}-defaults-match-declared-set" (enabledIn tier == declared)
  ) tiers;

  featureRules = lib.concatMapAttrs (
    n: d: lib.mapAttrs' (rule: ok: lib.nameValuePair "${n}-${rule}" ok) (rules n d)
  ) declarations;

  # A feature that cannot build on `system`: off by default, an assertion when
  # enabled, fine on another system.
  planted =
    (mkFeature "planted-unsupported" {
      description = "a feature that cannot build on this system";
      unsupported = [ homeSystem ];
    }).module;
  plantedHome =
    extraModule:
    (mkFixture {
      configs.home.planted = {
        system = homeSystem;
        modules = [
          { imports = [ planted ]; }
          extraModule
        ];
      };
    }).homeConfigurations.planted.config;
  # Home Manager throws its failed assertions on first access to the config.
  evaluates = c: (builtins.tryEval (builtins.deepSeq c.home.homeDirectory true)).success;
in
{
  feature-contract = mkEvalCheck "feature-contract" (
    featureRules
    // tierRules
    // {
      unsupported-is-off-by-default = !(plantedHome { }).atelier.features.planted-unsupported.enable;
      unsupported-enabled-is-an-assertion =
        !evaluates (plantedHome {
          atelier.features.planted-unsupported.enable = true;
        });
    }
  );
}
