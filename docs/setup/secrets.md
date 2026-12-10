# Secrets

Two ways to give a machine its API keys. Both are per machine.

## Plain file

Create `~/.config/secrets/env` by hand; every shell session sources it. It is
never committed. It is a plain shell file of `export` lines, and the
framework requires none of the variables: list whatever your own tools need.

```sh
mkdir -p ~/.config/secrets
cat > ~/.config/secrets/env <<'ENV'
export GITHUB_PERSONAL_ACCESS_TOKEN=""
export MY_SERVICE_PAT=""
ENV
$EDITOR ~/.config/secrets/env
```

If several of your own repos want the same secrets, point them at this one
path rather than keeping copies.

## sops-nix

Optional: secrets encrypted in git rather than living as an unmanaged local
file. It stays off until a Config sets `atelier.features.secrets.file`. Your
real secrets file belongs in your own private consumer flake, never in
nix-atelier. The template's `secrets/work.yaml.example` shows the shape.

### The age key

One age private key decrypts the file on every machine. Keep it in your
password manager, and place it on each machine at
`~/.config/sops/age/keys.txt` before the first switch (the platform pages
show how, and validate it with `age-keygen -y`). To make a new key instead:

```sh
mkdir -p ~/.config/sops/age && chmod 700 ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt   # prints your public key
chmod 600 ~/.config/sops/age/keys.txt
```

Put the public key in your consumer flake's `.sops.yaml` as the recipient (the
template ships `.sops.yaml.example` for the shape), then create the file:

```sh
sops secrets/<name>.yaml   # opens $EDITOR on a new file; save to encrypt
```

### The Config

```nix
atelier.features.secrets = {
  # Keys are the names used in the file; mode defaults to "file".
  secrets = {
    GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
    MY_SERVICE_PAT = { };
  };
  file = "${inputs.self}/secrets/<name>.yaml";
};
```

Each secret is `file` (the default) or `export`; the
`atelier.features.secrets.secrets` option's description says what each means.
The next switch decrypts them. To edit values later, run `sops` on the file
again; saving re-encrypts. If a token differs between two machines, give each
Config its own `file`.

On a Linux host with no user systemd manager (nix-user-chroot, a container),
also set `atelier.features.secrets.userSystemd = false`. Activation then runs
sops-nix's install script directly and keeps secrets under
`~/.local/state/sops-nix/` instead of `$XDG_RUNTIME_DIR`.

## Tokens for `just doctor`

`just doctor` checks that each configured service's token is valid. Without
the token in place, run `just doctor --offline`.
