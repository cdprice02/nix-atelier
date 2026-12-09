# Bootstrap Guide

First-time setup per target machine, by OS. Each section gives the
`bootstrap.sh` invocation first and the equivalent manual steps as a
fallback. Upgrading an existing v1/v2 fork instead of starting fresh? See
[docs/migrating-to-v3.md](migrating-to-v3.md).

**Before you start:** the `full` tier runs a first-party-vendor-hosted
`curl | bash` install script (`claude.ai/install.sh`) unconditionally on
first activation, to install Claude Code -- and does the same for any
`atelier.nativeInstallers` entry you declare yourself. This is a deliberate
design choice (Nix's rebuild cycle can't track Claude Code's release pace),
not an accident, but it's worth knowing before your first `switch`/apply
below runs it. See `modules/features/claude.nix` and
`modules/lib/native-installer.nix` for exactly what runs, and
[SECURITY.md](../SECURITY.md)'s scope section for how it's treated for
reporting purposes. Use `minimal` instead of `full` to opt out entirely.

______________________________________________________________________

## What you need first: your config flake

Every target below switches to a config in **your own flake**, not this
repo's placeholder one. Scaffold it once, on any machine, and push it to a
private repo of your own:

```sh
mkdir ~/my-config && cd ~/my-config
nix flake init -t github:cdprice02/nix-atelier
$EDITOR flake.nix
```

Fill in `identity` (`username`, `name`, `email`, `github.user`) and at least
one entry under `configs`. **`username` must match your actual `$USER`** on
the target machine: home-manager refuses to activate otherwise. See
`templates/default/README.md` (in [nix-atelier itself](https://github.com/cdprice02/nix-atelier/blob/main/templates/default/README.md))
for what every field accepts. Pin nix-atelier to a release tag in
`inputs.nix-atelier.url` (`github:cdprice02/nix-atelier/v5.0.0`): the script
checks out this repo at the tag your flake pins.

If you want a private overlay for a submodule this framework provisions
(e.g. a private Claude config), set `atelier.submodules` via your config's
`extraConfig`:

```nix
configs.home.full.extraConfig.atelier.submodules = {
  claude = "git@github.com:youruser/your-private-claude-config.git";
};
```

Home Manager activation adds the `private` remote and checks out a tracking
branch in that submodule on first `switch`, once this repo's own checkout
exists locally too, at `atelier.checkoutPath` (default `~/.nix-atelier`; set
it via `extraConfig` if your local clone lives elsewhere).

`configs.darwin.<name>.system` is `aarch64-darwin`: Intel Macs are not
supported from v5 and stay on v4.6.0 (see
[ADR 0003](adr/0003-intel-macs-are-dropped.md)).

## The script

`bootstrap.sh` takes a machine from nothing to a first switch. Start it from
a pinned tag, never `main`:

```sh
curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/v5.0.0/bootstrap.sh \
  | sh -s -- --config <name> --repo <owner/name>
```

| Flag                  | Meaning                                                                                                                                 |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `--config <name>`     | The config to switch to. Always required; the script never guesses one from the hostname.                                               |
| `--repo <owner/name>` | Fetch your config flake: `gh auth login` over HTTPS (device flow, no SSH key needed yet), then `gh repo clone` to `~/<name>`.           |
| `--from <path>`       | Use a flake already on this machine, for hosts that should hold no GitHub credential. Exactly one of `--repo` and `--from` is required. |
| `-- <args>`           | Everything after a bare `--` is appended to the build, e.g. `--override-input`.                                                         |

It detects the target and acts:

1. Installs Nix with the upstream official installer, if `nix` is missing
   (not Determinate Nix, so nix-darwin keeps managing `nix.*` on macOS).
   Flakes are enabled through `NIX_CONFIG` for the run only.
2. Gets your flake (`--repo` or `--from`).
3. Clones nix-atelier over HTTPS to `~/.nix-atelier` at the tag your flake
   pins (its locked revision if the pin is not a tag), with submodules. The
   submodules' SSH URLs are rewritten to HTTPS for that run only, since this
   machine has no GitHub key yet.
4. Switches: `nh darwin switch` (macOS), `nh home switch -b bk` (Linux),
   `nh os switch` (NixOS).
5. Prints the generated SSH public key and stops.

Every step checks before acting, so rerunning after a failure or after a
manual step continues where it left off. Two steps need you, and the script
stops with instructions (exit code 2) rather than guessing:

- **The age key.** If your config uses sops-nix and
  `~/.config/sops/age/keys.txt` is missing, the script stops before the
  switch. Copy the key over from a machine that has it, or see
  [Secrets](#secrets) below.
- **Registering the SSH key.** The first switch generates
  `~/.ssh/<sshKey>`; add its public key at
  <https://github.com/settings/keys>, then rerun so private submodule
  overlays can check out over SSH.

______________________________________________________________________

## macOS (nix-darwin)

### Script

```sh
curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/v5.0.0/bootstrap.sh \
  | sh -s -- --config <name> --repo <owner/name>
```

Installs Nix with the multi-user installer (it asks for your password via
`sudo`), then does the first apply. nix-darwin has no separate installer, so
the first apply runs it straight from the flake; the script first moves
`/etc/nix/nix.conf`, `/etc/bashrc` and `/etc/zshrc` aside (to
`<file>.before-nix-darwin`), which nix-darwin refuses to overwrite. Once
`darwin-rebuild` exists, reruns go through `nh darwin switch`.

### Manual fallback

1. Install Nix (multi-user):

   ```sh
   sh <(curl -L https://nixos.org/nix/install) --daemon
   ```

   There is no separate "enable experimental features" step: the apply
   below passes `--extra-experimental-features` itself, because the flake
   features have to be enabled *for root* (the apply runs under `sudo`), and
   `~/.config/nix/nix.conf` would only affect your own user. Once nix-darwin
   has run it manages `/etc/nix/nix.conf` (`system/darwin.nix` sets
   `nix.settings.experimental-features`).

2. Scaffold your flake (above), then clone this repo over HTTPS so the
   submodule symlinks resolve (a `git@github.com:` remote needs an SSH key
   you don't have yet):

   ```sh
   git clone --recurse-submodules https://github.com/cdprice02/nix-atelier.git ~/.nix-atelier
   ```

3. First apply:

   ```sh
   sudo mv /etc/nix/nix.conf /etc/nix/nix.conf.before-nix-darwin   # likewise /etc/bashrc, /etc/zshrc, if present
   cd ~/my-config
   sudo nix --extra-experimental-features "nix-command flakes" \
     run nix-darwin -- switch --flake .#<name>
   ```

   nh can't do this first apply: it runs its profile step under `sudo` with a
   reset environment, and root's nix has no flakes until nix-darwin manages
   `/etc/nix/nix.conf`. Every later apply goes through nh, which prints the
   package and closure-size diff and elevates on its own:

   ```sh
   nh darwin switch -H <name> .
   ```

nix-darwin's `system/darwin.nix` sets `programs.zsh.enable = true`, which
registers zsh as an available login shell, so there is no default-shell step
here. macOS trusts certificates in the system keychain, so the CA step below
does not apply. Continue with [Secrets](#secrets), then
[SSH key](#ssh-key).

______________________________________________________________________

## Linux with root and systemd (including WSL2)

The common case: a distro or a WSL2 instance with systemd enabled, and a
user with `sudo`.

WSL2 needs systemd turned on first. In `/etc/wsl.conf`:

```ini
[boot]
systemd=true
```

then `wsl --shutdown` from Windows and reopen the distro.

### Script

Run as your own user, not root:

```sh
curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/v5.0.0/bootstrap.sh \
  | sh -s -- --config <name> --repo <owner/name>
```

Installs the multi-user daemon Nix, then runs
`nh home switch -c <name> -b bk`. `-b bk` is required on the first switch of
any machine that already has shell dotfiles: Home Manager refuses to
overwrite an existing `~/.bashrc`, `~/.profile` or `~/.zshrc` and aborts with
`Existing file '...' would be clobbered`. Nearly every distro (and WSL2) ships
those from `/etc/skel`, so this is the normal case. `-b bk` renames each
conflicting file to `<name>.bk` instead.

With `sudo` but no systemd (a container, WSL2 without systemd), the script
installs single-user Nix (`--no-daemon`) instead.

### Manual fallback

1. Install Nix and enable flakes:

   ```sh
   sh <(curl -L https://nixos.org/nix/install) --daemon   # --no-daemon without systemd
   mkdir -p ~/.config/nix
   echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
   ```

   Open a new shell (or source the profile script the installer names).

2. Scaffold your flake (above) and clone this repo:

   ```sh
   git clone --recurse-submodules https://github.com/cdprice02/nix-atelier.git ~/.nix-atelier
   ```

   Clone over HTTPS: a `git@github.com:` remote needs an SSH key registered
   with GitHub, and the first switch is what generates yours. If the checkout
   doesn't live at `~/.nix-atelier`, set `atelier.checkoutPath` to match.

3. Apply, using the config name from your `flake.nix`:

   ```sh
   cd ~/my-config
   nix flake check                                         # validate first
   nix run nixpkgs#nh -- home switch -c <name> -b bk .
   ```

[nh](https://github.com/nix-community/nh) builds the config, prints the
package and closure-size diff, then activates. After the first apply
nix-atelier's own `nh` is on PATH:

```sh
nh home switch -c <name> .   # subsequent applies
```

`-n` shows the diff without activating; `-a` asks before activating. Inside
a clone of this repo itself, `just switch <name>` does the same and detects
the platform for you.

Continue with [Secrets](#secrets), [Corporate CA](#corporate-or-self-signed-ca-certificate-linux),
[Default shell](#default-shell-linux-optional), then [SSH key](#ssh-key).

______________________________________________________________________

## Linux without root (nix-user-chroot)

For hosts where you have no `sudo`, such as an HPC login node. Needs
unprivileged user namespaces; if the host disables them this path cannot
work. `git` and `curl` must already be installed.

### Script

```sh
curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/v5.0.0/bootstrap.sh \
  | sh -s -- --config <name> --from <path>
```

With no `sudo` on PATH, the script downloads the
[nix-user-chroot](https://github.com/nix-community/nix-user-chroot) static
binary to `~/.local/bin`, installs single-user Nix into `~/.nix` through it,
and runs every Nix command inside the chroot. A host with no `sudo` usually
also holds no GitHub credential you want, so `--from` (a flake copied onto
the machine) is the usual choice; `--repo` works too if the host can reach
GitHub.

Set `atelier.sops.userSystemd = false` in your config here: there is no user
systemd manager for sops-nix to drive (see [Secrets](#secrets)).

What the script leaves to you, because it is site-specific: getting every
login into the chroot. Home Manager's shell setup only runs inside it, so a
site typically adds a line to `~/.bash_profile` that re-executes the login
shell under `nix-user-chroot ~/.nix`, guarded so it runs once and not on
non-interactive sessions. Test it from a second session before closing the
first.

### Manual fallback

```sh
mkdir -p ~/.local/bin ~/.nix
curl -fsSL -o ~/.local/bin/nix-user-chroot \
  https://github.com/nix-community/nix-user-chroot/releases/download/1.2.2/nix-user-chroot-bin-1.2.2-"$(uname -m)"-unknown-linux-musl
chmod +x ~/.local/bin/nix-user-chroot
curl -fsSL -o /tmp/nix-install https://nixos.org/nix/install
~/.local/bin/nix-user-chroot ~/.nix sh /tmp/nix-install --no-daemon
~/.local/bin/nix-user-chroot ~/.nix bash -l      # a shell inside the chroot
```

Inside that shell, follow the manual steps of the section above: enable
flakes in `~/.config/nix/nix.conf`, clone this repo to `~/.nix-atelier` over
HTTPS, and `nh home switch -c <name> -b bk .`.

Continue with [Secrets](#secrets), then [SSH key](#ssh-key).

______________________________________________________________________

## NixOS

Supported as a config kind, build-verified only: this repo's own
`nixosConfigurations.full-nixos`/`full-nixos-aarch64` build against a
synthetic hardware fixture (`tests/fixtures/nixos-hardware-stub.nix`), not
real hardware -- there is none in this loop to test against, and these two
were never meant to run `nixos-rebuild switch` anywhere. The script's NixOS
path below has not been run on real hardware either.

Scaffold your config as above, but set `configs.nixos.<name>` instead,
pointing `hardwareModule` at your own machine's real
`hardware-configuration.nix` (generate one with `nixos-generate-config`, the
standard NixOS tool, on the target machine).

### Script

```sh
curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/v5.0.0/bootstrap.sh \
  | sh -s -- --config <name> --repo <owner/name>
```

Skips the Nix install and runs `nh os switch -H <name>`.

### Manual fallback

Nix is already present; enable flakes if your system config doesn't
(`nix.settings.experimental-features = [ "nix-command" "flakes" ];` in
`/etc/nixos/configuration.nix`, then `sudo nixos-rebuild switch` once). Then:

```sh
git clone --recurse-submodules https://github.com/cdprice02/nix-atelier.git ~/.nix-atelier
cd ~/my-config
nix run nixpkgs#nh -- os switch -H <name> .
```

______________________________________________________________________

## Windows

Not supported outside WSL2. Install WSL2 (`wsl --install` from an
administrator PowerShell), open the Linux distro, and follow
[Linux with root and systemd](#linux-with-root-and-systemd-including-wsl2).
The script exits with this pointer if it detects a native Windows shell.

______________________________________________________________________

## After the first switch

### Secrets

Create `~/.config/secrets/env` and fill in your API keys (see
`secrets.env.example` in [nix-atelier](https://github.com/cdprice02/nix-atelier/blob/main/secrets.env.example) for the exact format):

```sh
mkdir -p ~/.config/secrets
cat > ~/.config/secrets/env <<'EOF'
export GITHUB_PERSONAL_ACCESS_TOKEN=""
EOF
$EDITOR ~/.config/secrets/env
```

This file is sourced by every shell session. It is gitignored and never committed.

**Optional: sops-nix instead of the manual copy above.** Off unless your
config's `extraConfig` sets `atelier.sops.file`; there's no separate on/off
flag. Only worth it if you want secrets encrypted in git rather than living
purely as an unmanaged local file. This repo's own `secrets/secrets.yaml.example`
is not something you point `atelier.sops.file` at directly: it's encrypted
for a placeholder recipient nobody holds the private half of, so it exists
purely to show the shape. Your real file belongs in your own private config
repo instead, never here.

The age key is the one thing the bootstrap script cannot fetch: place the
same `~/.config/sops/age/keys.txt` on every machine that decrypts the file
(`chmod 600`), or generate a new one and re-encrypt:

```sh
# 1. Generate your own age keypair
mkdir -p ~/.config/sops/age && chmod 700 ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt   # prints your public key
chmod 600 ~/.config/sops/age/keys.txt

# 2. In your own private repo: create .sops.yaml with your public key as the
#    recipient (see templates/default/.sops.yaml.example for the shape,
#    or this repo's own .sops.yaml), then:
sops secrets.yaml   # opens $EDITOR on a new file; save to encrypt
```

In your `flake.nix`:

```nix
configs.home.full.extraConfig.atelier.sops = {
  # Keys are whatever names you used above; mode defaults to "file".
  secrets = {
    GITHUB_PERSONAL_ACCESS_TOKEN.mode = "export";
    MY_SERVICE_PAT = { };
  };
  file = "/absolute/path/to/your-private-repo/secrets.yaml";
};
```

Each secret has a mode. `file` (the default) decrypts it to a file of its own,
`config.sops.secrets.<name>.path`, for whatever needs it to read; it is not
in any shell environment, so child processes, tmux panes and agents do not
inherit it. `export` also exports it as an environment variable from
`~/.config/secrets/env` in every shell, so use it only for a variable a tool
insists on finding in its environment. `~/.config/secrets/env` is rendered
only when at least one secret is `export`.

The next switch decrypts them from your `atelier.sops.file`: the manual
copy/fill step above becomes unnecessary for the secrets you declare. To edit the encrypted values later: `sops secrets.yaml` in your private repo (opens `$EDITOR` with the decrypted
plaintext; saving re-encrypts automatically). If a token genuinely differs
between two of your machines, give each machine's config its own
`atelier.sops.file` pointing at a separate encrypted file, rather than sharing one.

On a Linux host with no user systemd manager (Nix under `nix-user-chroot`, a
container), also set `atelier.sops.userSystemd = false`. sops-nix normally
decrypts through a systemd user service; with this off, activation runs the
same install script directly and secrets are kept under
`~/.local/state/sops-nix/` instead of `$XDG_RUNTIME_DIR`.

### Corporate or self-signed CA certificate (Linux)

Linux and WSL2 only; macOS trusts the system keychain. `env.nix` points
Nix-managed tools (curl, AWS CLI, Python `requests`, npm) at the system CA
bundle (`/etc/ssl/certs/ca-certificates.crt`) via `SSL_CERT_FILE`,
`NODE_EXTRA_CA_CERTS`, and `REQUESTS_CA_BUNDLE`: Nix-built binaries don't
inherit the system trust store automatically the way distro-packaged ones do.
If your network sits behind a TLS-inspecting proxy, install the corporate
root CA into that system bundle the normal distro way (e.g.
`update-ca-certificates` after copying it into
`/usr/local/share/ca-certificates/`), and nothing in this repo needs to know
about it separately.

### Default shell (Linux, optional)

Home Manager installs zsh but does not change the login shell: do this manually once:

```sh
_zsh="$(readlink -f ~/.nix-profile/bin/zsh)"
echo "$_zsh" | sudo tee -a /etc/shells
sudo chsh -s "$_zsh" <username>
```

After the next login the default shell will be zsh.

### SSH key

The activation script generates `~/.ssh/<sshKey>` (ed25519, passphraseless) if it does not
exist. After first apply, add the public key to GitHub:

```sh
cat ~/.ssh/<sshKey>.pub
# Paste at: https://github.com/settings/keys
```

`<sshKey>` is the prefix of your identity's email (derived automatically from
the `email` field in your `flake.nix`). Then rerun the same switch (or the
script) so private submodule overlays check out over SSH.

### Pre-commit hooks (contributors to this framework only)

Not part of consuming this framework: `pre-commit`/`.pre-commit-config.yaml`
are this repo's own dev tooling, not something a scaffolded config directory
has. Skip this unless you're also working inside a clone of nix-atelier
itself, e.g. to submit a framework improvement (see CONTRIBUTING.md).

`pre-commit` is installed by the `full` tier: no separate install needed.
After the first switch inside a clone of this repo, wire up the
hooks for that clone:

```sh
pre-commit install
```

This runs automatically on every `git commit` from that point on. To run all checks manually:

```sh
just precommit
```

(`just precommit` wraps `pre-commit run --all-files` in `nix develop`: the
treefmt hook resolves against the devShell's PATH, so a bare
`pre-commit run` outside it uses the wrong tool version or fails to find it.)
