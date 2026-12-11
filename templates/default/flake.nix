{
  description = "My nix-atelier config";

  inputs = {
    nix-atelier.url = "github:cdprice02/nix-atelier";
    # nix-atelier's own flake-parts, so the lock holds one copy.
    flake-parts.follows = "nix-atelier/flake-parts";
    # nix-atelier's own nix-darwin, so `nix run --inputs-from . nix-darwin`
    # (the first darwin switch) uses the locked revision.
    nix-darwin.follows = "nix-atelier/nix-darwin";
  };

  outputs =
    inputs@{ flake-parts, nix-atelier, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ nix-atelier.flakeModules.default ];

      # Where this flake's outputs are exposed; the Configs below each name
      # their own platform.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      atelier = {
        identity = {
          username = "yourusername"; # must match your real $USER
          name = "Your Name";
          email = "you@example.com";
          github.user = "yourgithubname";
          # github.id = 12345678; # optional; find yours at https://api.github.com/users/<user>
        };

        # Added to every Config's own `modules` / `systemModules`. Features,
        # `atelier.tier` and dotfiles are all options set inside a module.
        # sharedModules = [ { atelier.features.lang-rust.enable = true; } ];
        # sharedSystemModules = [ ];

        # One entry per Host, named however you like: the name is what you
        # switch to (`nh home switch -c full .`). Delete the ones you don't
        # need. Every `atelier.*` option is listed in docs/options.md and every
        # feature's tools in docs/tools.md, in the nix-atelier repository.
        #
        # stateVersion is yours to set per Config, to the release the Host
        # was first switched on, and it is not a version pin: never bump it
        # without reading `home-manager news` first. nix-atelier sets none, so
        # a Config without one fails to evaluate.
        configs = {
          home.full = {
            system = "x86_64-linux"; # or aarch64-linux / aarch64-darwin
            # gui.enable = true;
            modules = [
              {
                home.stateVersion = "26.11";
                # atelier.tier = "minimal"; # default is "full"
              }
            ];
          };

          # A second Config with its own features, plus its own settings
          # from configs/work.nix. Files inside this repo need no --impure;
          # `git add` them, since a flake only sees tracked files.
          home.work = {
            system = "x86_64-linux";
            modules = [
              ./configs/work.nix
              {
                home.stateVersion = "26.11";
                atelier.features.k8s.enable = false;
                # Secrets: see secrets/work.yaml.example and .sops.yaml.example.
                # atelier.features.secrets = {
                #   enable = true;
                #   file = "${inputs.self}/secrets/work.yaml";
                #   # mode "file" (default): decrypted to its own file only.
                #   # mode "export": also exported into every shell.
                #   secrets.GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
                # };
              }
            ];
          };

          # A headless Config: the tier is set here, extra packages in its
          # own configs/<name>.nix.
          # home.server = {
          #   system = "aarch64-linux";
          #   modules = [
          #     {
          #       home.stateVersion = "26.11";
          #       atelier.tier = "minimal";
          #     }
          #   ];
          # };

          # nix-darwin plus Home Manager. `modules` reach Home Manager;
          # `systemModules` are nix-darwin modules, merged after the
          # framework's own system/darwin.nix.
          darwin.laptop = {
            system = "aarch64-darwin";
            modules = [ { home.stateVersion = "26.11"; } ];
            systemModules = [
              {
                system.stateVersion = 6;
                # networking.hostName = "laptop";
                # homebrew.casks = [ "firefox" ];
                # # Taste, not framework defaults: dock, key repeat, dark mode.
                # system.defaults.dock.autohide = true;
                # system.defaults.NSGlobalDomain.AppleInterfaceStyle = "Dark";
                # system.defaults.NSGlobalDomain.KeyRepeat = 6;
              }
            ];
          };

          # A headless Mac, such as a build host: no default browser, no
          # desktop app casks, no copied apps.
          # darwin.builder = {
          #   system = "aarch64-darwin";
          #   gui.enable = false;
          #   modules = [ { home.stateVersion = "26.11"; } ];
          #   systemModules = [ { system.stateVersion = 6; } ];
          # };

          # NixOS plus Home Manager.
          # nixos.desktop = {
          #   system = "x86_64-linux";
          #   hardwareModule = ./hardware-configuration.nix;
          #   modules = [ { home.stateVersion = "26.11"; } ];
          #   systemModules = [ { system.stateVersion = "26.11"; } ];
          # };
        };
      };
    };
}
