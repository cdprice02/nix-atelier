# NixOS

Supported as a Config kind (`atelier.configs.nixos`), build-verified only: the
framework's own checks build NixOS Configs against a synthetic hardware
fixture, not real hardware. Run every command as your own user (the switch
elevates through `sudo` itself). Placeholders are defined in the
[setup index](README.md).

## 1. Prerequisites and flakes

NixOS ships Nix, `git`, `curl` and `ssh`. Enable flakes for your user:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
nix --version
```

The switch evaluates as your user, so this is enough for the steps below.
The Config's own `systemModules` keep flakes enabled system-wide afterward.

## 2. GitHub login

`gh` is not installed yet; run it through Nix. `--skip-ssh-key` leaves key
creation to the next step, which uses the path the framework expects.

```sh
nix run nixpkgs#gh -- auth login --hostname github.com --git-protocol ssh --skip-ssh-key --scopes admin:public_key
```

## 3. SSH key

```sh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "<email>" -f ~/.ssh/<key> -N ""
nix run nixpkgs#gh -- ssh-key add ~/.ssh/<key>.pub --title "$(hostname -s)"
echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> ~/.ssh/known_hosts
```

The host key is GitHub's published ed25519 key; compare it with
<https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints>
if you want to check it.

## 4. Age key

Skip this step if no Config sets `atelier.features.secrets.file`. Copy your age
private key from your password manager into place and validate it:

```sh
mkdir -p ~/.config/sops/age && chmod 700 ~/.config/sops/age
( umask 077; ${EDITOR:-nano} ~/.config/sops/age/keys.txt )
nix shell nixpkgs#age -c age-keygen -y ~/.config/sops/age/keys.txt
```

`age-keygen -y` prints the public key and exits 0 only when the file holds a
valid key. Check that it matches the recipient in your consumer flake's
`.sops.yaml`.

## 5. Clone your consumer flake

```sh
GIT_SSH_COMMAND="ssh -i $HOME/.ssh/<key> -o IdentitiesOnly=yes" \
  git clone git@github.com:<owner>/<repo>.git ~/<repo>
cd ~/<repo>
```

The Config's `hardwareModule` must point at this machine's real
`hardware-configuration.nix`. Generate it on the machine, copy it into the
repository, `git add` it (a flake only sees tracked files), and reference it
from the Config:

```sh
nixos-generate-config --show-hardware-config > hardware-configuration.nix
git add hardware-configuration.nix
```

## 6. First switch

Check that the Config evaluates (nothing is built or activated), using `just`
through Nix since the Config has not installed it yet:

```sh
nix run nixpkgs#just -- configs
nix run nixpkgs#just -- show <name>
```

Then switch. The switch needs the network.

```sh
nix run nixpkgs#nh -- os switch -H <name> .
```

## 7. `just switch`

Open a new terminal. `just` and `nh` are now installed. Every later switch is
this one command, which shows the package and closure-size diff before
activating, and defaults to the Config named after the machine's hostname:

```sh
cd ~/<repo>
just switch <name>
```

## 8. Doctor

```sh
just doctor
```

Reports where this machine has drifted from its Config. `just doctor --offline`
skips the token checks, which need your tokens in place; see
[Secrets](secrets.md).
