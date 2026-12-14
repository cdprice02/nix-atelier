# macOS

Apple Silicon only (`aarch64-darwin`); Intel Macs are not supported (see
[ADR 0003](../adr/0003-intel-macs-are-dropped.md)). The switch is
nix-darwin plus Home Manager, from a Config under `atelier.configs.darwin`.
Placeholders are defined in the [setup index](README.md).

A headless Mac, such as a build or CI host, is a darwin Config with
`gui.enable = false`. Every step below applies unchanged; the switch leaves out
the default browser, the desktop app casks and the copied app bundles, and the
Approval popups in step 9 mostly do not appear. Homebrew and the command-line
tools stay.

## 1. Xcode Command Line Tools

They provide `git` and `ssh`.

```sh
xcode-select --install
```

Wait for the installer window to finish, then confirm:

```sh
xcode-select -p
```

## 2. Nix

Install Nix with the upstream multi-user installer (it asks for your password
through `sudo`). Do not use Determinate Nix: nix-darwin has to manage
`nix.*` itself.

```sh
sh <(curl -L https://nixos.org/nix/install) --daemon
```

Open a new terminal, then enable flakes for your user:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
nix --version
```

## 3. GitHub login

`gh` is not installed yet; run it through Nix. `--skip-ssh-key` leaves key
creation to the next step, which uses the path the framework expects.

```sh
nix run nixpkgs#gh -- auth login --hostname github.com --git-protocol ssh --skip-ssh-key --scopes admin:public_key
```

## 4. SSH key

```sh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "<email>" -f ~/.ssh/<key> -N ""
nix run nixpkgs#gh -- ssh-key add ~/.ssh/<key>.pub --title "$(scutil --get LocalHostName)"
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

Check that the Config evaluates (nothing is built or activated), using `just`
through Nix since the Config has not installed it yet:

```sh first-switch
nix run nixpkgs#just -- configs
nix run nixpkgs#just -- show <name>
```

nix-darwin has no separate installer, so the first switch runs it straight
from the flake. It refuses to overwrite `/etc/nix/nix.conf`, `/etc/bashrc` and
`/etc/zshrc`, so move them aside first, and enable flakes for root explicitly
(root does not read your `nix.conf`). `--inputs-from .` runs the nix-darwin
your flake locks, rather than resolving the latest one from GitHub. The switch
needs the network.

```sh first-switch
for f in /etc/nix/nix.conf /etc/bashrc /etc/zshrc; do
  if [ -e "$f" ] && [ ! -e "$f.before-nix-darwin" ]; then sudo mv "$f" "$f.before-nix-darwin"; fi
done
sudo nix --extra-experimental-features "nix-command flakes" \
  run --inputs-from . nix-darwin -- switch --flake .#<name>
```

## 8. `just switch`

Open a new terminal (nix-darwin has changed the shell setup). `just` and `nh`
are now installed. Every later switch is this one command, which shows the
package and closure-size diff before activating, and defaults to the Config
named after the Host's hostname:

```sh
cd ~/<repo>
just switch <name>
```

`just switch <name> -n` shows the diff and stops; `-a` asks before
activating. The network is needed for Homebrew's updates.

To re-apply what is already built without the network, add `--offline`:
`just switch <name> --offline`. Nix then uses only the local store, and
Homebrew skips its update and upgrade for that run through a temporary
`~/.homebrew/brew.env` that the recipe removes when it ends. A leftover from
a killed run is removed at the next start; a `brew.env` of your own makes
`--offline` stop instead of overwriting it. Anything not yet in the store
(the first switch, a new cask or package, a changed input) fails with a hint
to rerun without `--offline`.

## 9. Approval popups

macOS asks you to approve some of what the switch installed. Accept each
prompt as it appears: Touch ID for `sudo`, a terminal asking to manage
other apps (Homebrew updating casks), and "Background Items Added"
notifications for launch agents. A prompt you dismissed can still be granted
in System Settings under Privacy & Security, or General, Login Items &
Extensions.

## 10. Doctor

```sh
just doctor
```

Reports where this Host has drifted from its Config. `just doctor --offline`
skips the token checks, which need your tokens in place; see
[Secrets](secrets.md).
