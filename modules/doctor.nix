# atelier-doctor, installed on every config. It is generated from the same
# options that set the config up (checkoutPath, the feature modules' own
# links), so what it checks cannot drift from what the framework wires.
#
# A feature that links into the checkout declares the link in
# atelier.doctor.checkoutLinks beside the link itself; a new kind of check
# goes in atelier.doctor.checks.
#
# Scope: a check is for a fact only the running machine knows (a decrypted
# secret, an installed binary, a token's expiry). A fact knowable at
# evaluation is an assertion or a flake check, never a doctor check.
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
        description = "Environment variable holding the ${service} token (the secret name the machine exports). Read when tokenFile has no content.";
      };
      tokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default =
          let
            name = config.atelier.doctor.online.${service}.tokenVar;
          in
          if config.sops.secrets ? ${name} then config.sops.secrets.${name}.path else null;
        defaultText = lib.literalMD "the path of the sops secret named by `tokenVar` when one is declared, otherwise `null`";
        description = "File holding the ${service} token. Read before tokenVar, so a secret decrypted to a file needs no exported variable. When neither yields a token the check warns and skips.";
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
