# Linux without root (nix-user-chroot)

For hosts where you have no `sudo`, such as an HPC login node. It needs
unprivileged user namespaces: if the host disables them this path cannot
work. `git`, `curl` and an SSH client must already be installed. Placeholders
are defined in the [setup index](README.md).

Every Nix command below runs inside the chroot shell opened in step 2. Open it
again with `~/.local/bin/nix-user-chroot ~/.nix bash -l` whenever you start a
new session.

## 1. nix-user-chroot

```sh
mkdir -p ~/.local/bin ~/.nix
curl -fsSL -o ~/.local/bin/nix-user-chroot \
  "https://github.com/nix-community/nix-user-chroot/releases/download/1.2.2/nix-user-chroot-bin-1.2.2-$(uname -m)-unknown-linux-musl"
chmod +x ~/.local/bin/nix-user-chroot
```

## 2. Nix

Install single-user Nix into `~/.nix` through the chroot, then open a shell in
it and enable flakes for your user:

```sh
curl -fsSL -o ~/nix-install.sh https://nixos.org/nix/install
~/.local/bin/nix-user-chroot ~/.nix sh ~/nix-install.sh --no-daemon
~/.local/bin/nix-user-chroot ~/.nix bash -l
```

In that shell:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
nix --version
```

## 3. GitHub login

```sh
nix run nixpkgs#gh -- auth login --hostname github.com --git-protocol ssh --skip-ssh-key --scopes admin:public_key
```

On a host with no browser, choose the device-code flow when `gh` offers it.

## 4. SSH key

```sh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "<email>" -f ~/.ssh/<key> -N ""
nix run nixpkgs#gh -- ssh-key add ~/.ssh/<key>.pub --title "$(hostname -s)"
echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> ~/.ssh/known_hosts
```

The host key is GitHub's published ed25519 key; compare it with
<https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints>
if you want to check it.

## 5. Age key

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

## 6. Clone your consumer flake

```sh
GIT_SSH_COMMAND="ssh -i $HOME/.ssh/<key> -o IdentitiesOnly=yes" \
  git clone git@github.com:<owner>/<repo>.git ~/<repo>
cd ~/<repo>
```

## 7. First switch

There is no user systemd manager for sops-nix to drive here. In this Config's
`modules`, set `atelier.features.secrets.userSystemd = false` if it uses
secrets.

Check that the Config evaluates (nothing is built or activated), using `just`
through Nix since the Config has not installed it yet:

```sh
nix run nixpkgs#just -- configs
nix run nixpkgs#just -- show <name>
```

Then switch. `-b bk` renames an existing `~/.bashrc`, `~/.profile` or
`~/.zshrc` to `<name>.bk` instead of failing. The switch needs the network.

```sh
nix run nixpkgs#nh -- home switch -c <name> -b bk .
```

## 8. `just switch`

`just` and `nh` are now installed in the chroot. Every later switch is this
one command, which shows the package and closure-size diff before activating,
and defaults to the Config named after the machine's hostname:

```sh
cd ~/<repo>
just switch <name>
```

## 9. Enter the chroot at login

Home Manager's shell setup only exists inside the chroot, so every login must
re-execute its shell there. What is right depends on the site; a common form
is a guarded line in `~/.bash_profile` that does so once, for interactive
shells only:

```sh
if [ -z "${NIX_USER_CHROOT:-}" ] && [ -t 0 ] && [ -x "$HOME/.local/bin/nix-user-chroot" ]; then
  export NIX_USER_CHROOT=1
  exec "$HOME/.local/bin/nix-user-chroot" "$HOME/.nix" bash -l
fi
```

Test it from a second session before closing the first.

## 10. Doctor

```sh
just doctor
```

Reports where this machine has drifted from its Config. `just doctor --offline`
skips the token checks, which need your tokens in place; see
[Secrets](secrets.md).
