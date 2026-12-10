# The git commit identity derived from the Config's identity: the GitHub
# noreply address, with or without the numeric user id.
{ mkEvalCheck, mkFixture, ... }:
let
  configs = mkFixture {
    configs.home = {
      with-id = {
        system = "x86_64-linux";
        identity.github.id = 4242;
      };
      without-id.system = "x86_64-linux";
    };
  };
  commitEmail = name: configs.homeConfigurations.${name}.config.programs.git.settings.user.email;
in
{
  git-identity = mkEvalCheck "git-identity" {
    noreply-with-id = commitEmail "with-id" == "4242+testuser@users.noreply.github.com";
    noreply-without-id = commitEmail "without-id" == "testuser@users.noreply.github.com";
  };
}
