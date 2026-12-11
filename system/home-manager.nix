# The only place the Home Manager user is keyed by username. System modules
# read that user's config through the `hmConfig` argument and add to it
# through `atelier.homeManager`, so how the user is keyed is decided once.
{
  config,
  lib,
  user,
  ...
}:
{
  options.atelier.homeManager = lib.mkOption {
    type = lib.types.deferredModule;
    default = { };
    description = ''
      Home Manager config a system module contributes to the Config's user,
      for settings only the system side can derive.
    '';
  };

  config = {
    _module.args.hmConfig = config.home-manager.users.${user.username};
    home-manager.users.${user.username}.imports = [ config.atelier.homeManager ];
  };
}
