# The one module argument through which modules reach the framework's shell
# helpers, so no module imports them by relative path. Home Manager and
# system (darwin, NixOS) module sets each import this file; both see the same
# helpers.
{ lib, ... }:
{
  _module.args.atelierLib = {
    # Records and reports failed activation steps.
    failures = import ./lib/activation-failures.nix;
    # The file every shell sources and the secrets feature renders to, relative
    # to HOME.
    secretsEnvFile = ".config/secrets/env";
    # Bodies for atelier.doctor.checks.
    doctorChecks = import ../lib/doctorChecks.nix { inherit lib; };
  };
}
