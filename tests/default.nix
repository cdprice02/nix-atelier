# The explicit lists of check files, split into system-invariant (`lint`) and
# per-system. Each file takes the shared context and returns an attrset of
# check name -> derivation; a name defined twice fails evaluation instead of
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
    ./feature-contract.nix
    ./gui.nix
    ./darwin-apps.nix
    ./bitwarden.nix
    ./env.nix
    ./dotfiles.nix
    ./git-identity.nix
    ./template.nix
    ./docs-tools.nix
    ./hm-lookup.nix
    ./style.nix
  ];
  perSystemFiles = [
    ./secrets.nix
    ./native-installers.nix
    ./doctor.nix
    ./nmt
    ./template-eval-script.nix
    ./tmux-sessionizer.nix
  ];
  collect =
    files:
    lib.foldl' (
      acc: file:
      let
        checks = lib.mapAttrs (
          name: drv:
          assert drv.name == name || throw "${toString file}: check ${name} is named ${drv.name}";
          drv
        ) (import file args);
        clash = lib.intersectAttrs acc checks;
      in
      assert
        clash == { } || throw "${toString file}: duplicate check ${toString (builtins.attrNames clash)}";
      acc // checks
    ) { } files;
  lint = collect lintFiles;
  perSystem = collect perSystemFiles;
  shared = lib.intersectAttrs lint perSystem;
in
assert shared == { } || throw "check defined in both sets: ${toString (builtins.attrNames shared)}";
{
  inherit lint perSystem;
}
