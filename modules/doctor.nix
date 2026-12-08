# atelier-doctor, installed on every config. It is generated from the same
# options that set the config up (checkoutPath, the feature modules' own
# links), so what it checks cannot drift from what the framework wires.
#
# A feature that links into the checkout declares the link in
# atelier.doctor.checkoutLinks beside the link itself; a new kind of check
# goes in atelier.doctor.checks.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  mkDoctor = pkgs.callPackage ../lib/mkDoctor.nix { };
in
{
  options.atelier.doctor = {
    pinnedRev = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Commit the checkout must be on. Filled from the framework's own flake input rev; null when that is unknown (a dirty tree), which skips the rev check.";
    };

    checkoutLinks = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Absolute paths that must resolve to something, keyed by a short label for the report. Feature modules add the links and includes they point into the checkout.";
    };

    online = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether atelier-doctor asks each configured service if its token is valid and when it expires. `atelier-doctor --offline` skips these checks for one run.";
      };
    }
    // lib.genAttrs [ "github" "gitlab" "jira" ] (service: {
      url = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = if service == "github" then "https://api.github.com" else null;
        description = "Base URL of the ${service} API, without a trailing slash. Null skips the ${service} token check.";
      };
      tokenVar = lib.mkOption {
        type = lib.types.str;
        default =
          {
            github = "GITHUB_PERSONAL_ACCESS_TOKEN";
            gitlab = "GITLAB_ACCESS_TOKEN";
            jira = "JIRA_PAT";
          }
          .${service};
        description = "Environment variable holding the ${service} token (the secret name the machine exports). The check is skipped when it is unset.";
      };
    });

    checks = lib.mkOption {
      type = lib.types.attrsOf lib.types.lines;
      default = { };
      description = "Extra checks, keyed by name. Each is a shell function body that calls `problem \"message\"` once per finding.";
    };
  };

  config.home.packages = [
    (mkDoctor {
      inherit (config.atelier) checkoutPath;
      inherit (config.atelier.doctor) pinnedRev checks;
      online = {
        inherit (config.atelier.doctor.online) enable;
        services = {
          inherit (config.atelier.doctor.online) github gitlab jira;
        };
      };
      links = config.atelier.doctor.checkoutLinks;
    })
  ];
}
