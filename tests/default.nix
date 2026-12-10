# The one explicit list of eval-check files. Each file takes the shared
# context and returns an attrset of check name -> derivation; a name defined
# twice fails evaluation instead of silently shadowing.
ctx:
let
  inherit (ctx.pkgs) lib;
  mkEvalCheck = import ./mk-eval-check.nix { inherit (ctx) pkgs; };
  testIdentity = {
    username = "testuser";
    name = "Test User";
    email = "test@example.com";
    github.user = "testuser";
  };
  args = ctx // {
    inherit lib mkEvalCheck testIdentity;
  };
  files = [
    ./schema.nix
    ./flake-module.nix
    ./options.nix
    ./feature-contract.nix
    ./gui.nix
    ./bitwarden.nix
    ./secrets.nix
    ./env.nix
    ./native-installers.nix
    ./dotfiles.nix
    ./doctor.nix
    ./template.nix
    ./style.nix
    ./nmt-instances.nix
  ];
in
lib.foldl' (
  acc: file:
  let
    checks = import file args;
    clash = lib.intersectAttrs acc checks;
  in
  assert
    clash == { } || throw "${toString file}: duplicate check ${toString (builtins.attrNames clash)}";
  acc // checks
) { } files
