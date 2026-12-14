# Boots a NixOS Config under QEMU and waits for multi-user.target. The test
# node imports the Config's own module list, so what boots is the Config
# itself, not a copy of it. Only the root filesystem and bootloader differ:
# the test driver replaces them (the Config's hardware module is a stub, see
# tests/fixtures/nixos-hardware-stub.nix).
#
# Not a flake check: it needs /dev/kvm, which a plain `nix flake check` job
# does not have. It is exposed as a package-like output and built by its own
# workflow job.
{ pkgs, nixosConfig }:
let
  inherit (nixosConfig) config;
in
pkgs.testers.runNixOSTest {
  name = "nixos-boot-${config.networking.hostName}";
  # Keep the Config's own nixpkgs.pkgs: it carries the allowUnfree setting
  # the Config's packages need.
  node.pkgs = pkgs.lib.mkForce null;
  node.specialArgs.user = config.home-manager.extraSpecialArgs.user;
  nodes.machine = {
    imports = nixosConfig._module.args.modules;
    virtualisation.memorySize = 2048;
  };
  testScript = ''
    machine.start()
    machine.wait_for_unit("multi-user.target")
  '';
}
