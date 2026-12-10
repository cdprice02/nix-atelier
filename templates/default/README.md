# My nix-atelier config

Scaffolded by `nix flake init -t github:cdprice02/nix-atelier`.

```text
flake.nix              # atelier.identity + one entry per machine
machines/work.nix      # settings only the `work` machine gets
secrets/*.yaml.example # the shape of a machine's sops secrets file
.sops.yaml.example     # who can decrypt them
```

## Next steps

1. Edit `flake.nix`: fill in your real `atelier.identity`, then keep, rename
   or delete the example configs. Copy `machines/work.nix` for another machine
   that needs its own settings.

2. `git init && git add -A`: a flake only sees files git tracks.

3. `nix flake check` to validate: a misspelled field is a real error, not a
   silent no-op.

4. Apply it with [nh](https://github.com/nix-community/nh), which shows the
   package and closure-size diff before activating (`-n` stops after the
   diff). nix-atelier installs nh, so only the first switch differs:

   - Home Manager: `nix run nixpkgs#nh -- home switch -c <name> -b bk .`
     the first time, then `nh home switch -c <name> .`. nh needs
     `experimental-features = nix-command flakes` in `nix.conf`.
   - nix-darwin: the first switch has to be
     `sudo nix --extra-experimental-features "nix-command flakes" run nix-darwin -- switch --flake .#<name>`,
     because flakes aren't enabled for root until nix-darwin manages
     `/etc/nix/nix.conf`. After that, `nh darwin switch -H <name> .`

## stateVersion

Each Config sets its own `home.stateVersion` (and `system.stateVersion` for
darwin and NixOS) in its `modules` and `systemModules`. nix-atelier sets none,
so a Config without one fails to evaluate. Use the release the machine is
first switched on, and do not bump it without reading `home-manager news`:
it gates migrations, it is not a version pin.

## Secrets

Optional: without them, nix-atelier reads `~/.config/secrets/env` instead.

1. `age-keygen -o ~/.config/sops/age/keys.txt` prints your public key.
2. Rename `.sops.yaml.example` to `.sops.yaml` and put that key in it.
3. `sops secrets/work.yaml` and add the keys `secrets/work.yaml.example`
   lists.
4. Uncomment `atelier.features.secrets` in the `work` config's `modules`.

## Where to look next

- [`lib/flake-module.nix`](https://github.com/cdprice02/nix-atelier/blob/main/lib/flake-module.nix)
  declares `atelier.identity`, `atelier.sharedModules`,
  `atelier.sharedSystemModules` and every field of
  `atelier.configs.home`/`.darwin`/`.nixos`.
- [`modules/features/`](https://github.com/cdprice02/nix-atelier/tree/main/modules/features)
  lists every feature; turn one on or off with
  `atelier.features.<name>.enable` in a Config's `modules`.
- [`modules/machine.nix`](https://github.com/cdprice02/nix-atelier/blob/main/modules/machine.nix)
  documents the per-machine `atelier.*` options: set any of them in a
  Config's `modules`.
- [`docs/bootstrap.md`](https://github.com/cdprice02/nix-atelier/blob/main/docs/bootstrap.md)
  covers installing Nix and per-platform setup.
