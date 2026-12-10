# Windows Subsystem for Linux 2

WSL2 with systemd, inside a distro such as Ubuntu, with a user that has
`sudo`. Native Windows is not supported. Placeholders are defined in the
[setup index](README.md).

## 1. Install WSL2 and turn on systemd

From an administrator PowerShell on Windows:

```powershell
wsl --install -d Ubuntu
```

Open the distro and create your user. Make sure that user's name is the
`username` in your identity. Then, inside the distro, enable systemd:

```sh
printf '[boot]\nsystemd=true\n' | sudo tee /etc/wsl.conf
```

Back in PowerShell, restart the instance, then reopen the distro:

```powershell
wsl --shutdown
```

Confirm systemd runs (it prints `running` or `degraded`):

```sh
systemctl is-system-running
```

Run every command below as your own user, not root, inside the distro.

## 2. Prerequisites

`git`, `curl`, `xz` and an SSH client must exist. On Debian and Ubuntu:

```sh
sudo apt-get update
sudo apt-get install -y git curl xz-utils openssh-client ca-certificates
```

## 3. Nix

Install Nix with the upstream multi-user installer:

```sh
sh <(curl -L https://nixos.org/nix/install) --daemon
```

Open a new terminal, then enable flakes for your user:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
nix --version
```

## 4. GitHub login

`gh` is not installed yet; run it through Nix. `--skip-ssh-key` leaves key
creation to the next step, which uses the path the framework expects.

```sh
nix run nixpkgs#gh -- auth login --hostname github.com --git-protocol ssh --skip-ssh-key --scopes admin:public_key
```

## 5. SSH key

```sh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "<email>" -f ~/.ssh/<key> -N ""
nix run nixpkgs#gh -- ssh-key add ~/.ssh/<key>.pub --title "$(hostname -s)"
echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> ~/.ssh/known_hosts
```

The host key is GitHub's published ed25519 key; compare it with
<https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints>
if you want to check it.

## 6. Age key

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

## 7. Clone your consumer flake

```sh
GIT_SSH_COMMAND="ssh -i $HOME/.ssh/<key> -o IdentitiesOnly=yes" \
  git clone git@github.com:<owner>/<repo>.git ~/<repo>
cd ~/<repo>
```

## 8. First switch

Check that the Config evaluates (nothing is built or activated), using `just`
through Nix since the Config has not installed it yet:

```sh
nix run nixpkgs#just -- configs
nix run nixpkgs#just -- show <name>
```

Then switch. `-b bk` is needed on a machine that already has shell dotfiles:
Home Manager refuses to overwrite an existing `~/.bashrc`, `~/.profile` or
`~/.zshrc`, and `-b bk` renames each one to `<name>.bk` instead. The switch
needs the network.

```sh
nix run nixpkgs#nh -- home switch -c <name> -b bk .
```

## 9. `just switch`

Open a new terminal. `just` and `nh` are now installed. Every later switch is
this one command, which shows the package and closure-size diff before
activating, and defaults to the Config named after the machine's hostname:

```sh
cd ~/<repo>
just switch <name>
```

`just switch <name> -n` shows the diff and stops; `-a` asks before
activating.

## 10. Doctor

```sh
just doctor
```

Reports where this machine has drifted from its Config. `just doctor --offline`
skips the token checks, which need your tokens in place; see
[Secrets](secrets.md). For a corporate proxy or zsh as the login shell, see
[Linux extras](linux-extras.md).
