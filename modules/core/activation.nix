# Reports every activation step that recorded a failure, after all other
# steps have run, so one failed step never hides the rest and the switch still
# ends non-zero.
{
  config,
  lib,
  atelierLib,
  ...
}:
{
  home.activation.atelierFailureReport = lib.hm.dag.entryAfter (lib.attrNames (
    # Naming every other step orders the report last without a list to keep in sync.
    lib.removeAttrs config.home.activation [ "atelierFailureReport" ]
  )) atelierLib.failures.report;
}
