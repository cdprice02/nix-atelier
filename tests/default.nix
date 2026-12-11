# The explicit lists of area files, split into system-invariant (`lint`) and
# per-system. Each file takes the shared context and returns an attrset of
# check name -> derivation (or `{ lint; perSystem; }` for an area with both); a name defined twice fails evaluation instead of
# silently shadowing.
ctx:
let
  inherit (ctx.pkgs) lib;
  mkEvalCheck = import ./mk-eval-check.nix { inherit (ctx) pkgs; };
  testIdentity = import ./identity.nix;
  fixtures = import ./fixtures.nix {
    inherit lib;
    inherit (ctx) inputs self;
    identity = testIdentity;
  };
  args =
    ctx
    // fixtures
    // {
      inherit lib mkEvalCheck testIdentity;
    };
  # Checks whose result does not depend on the system they run on: built once,
  # by the lint job. Everything in `perSystem` instantiates or runs something
  # for its own system.
  lintFiles = [
    ./schema.nix
    ./gui.nix
    ./actions.nix
    ./hygiene.nix
    ./formatter.nix
    ./style.nix
  ];
  perSystemFiles = [
    ./secrets.nix
    ./doctor.nix
    ./nmt
    ./tmux-sessionizer.nix
  ];
  # Areas with checks on both sides: each returns `{ lint; perSystem; }`.
  splitFiles = [
    ./features.nix
    ./template.nix
  ];
  # One entry per area file and side, so a duplicate names its file.
  entries =
    side: whole: split:
    map (file: {
      inherit file;
      checks = import file args;
    }) whole
    ++ map (file: {
      inherit file;
      checks = (import file args).${side};
    }) split;
  collect =
    entries:
    lib.foldl' (
      acc: entry:
      let
        inherit (entry) file;
        checks = lib.mapAttrs (
          name: drv:
          assert drv.name == name || throw "${toString file}: check ${name} is named ${drv.name}";
          drv
        ) entry.checks;
        clash = lib.intersectAttrs acc checks;
      in
      assert
        clash == { } || throw "${toString file}: duplicate check ${toString (builtins.attrNames clash)}";
      acc // checks
    ) { } entries;
  lint = collect (entries "lint" lintFiles splitFiles);
  perSystem = collect (entries "perSystem" perSystemFiles splitFiles);
  shared = lib.intersectAttrs lint perSystem;
in
assert shared == { } || throw "check defined in both sets: ${toString (builtins.attrNames shared)}";
{
  inherit lint perSystem;
}
