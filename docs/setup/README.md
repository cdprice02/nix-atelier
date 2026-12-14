# Setup

First-time setup of a Host, one page per platform. Each page runs top to
bottom on a fresh Host of its kind, over SSH, and ends with a working
Config and a clean `just doctor`.

| Platform                             | Page                                 |
| ------------------------------------ | ------------------------------------ |
| macOS (Apple Silicon, nix-darwin)    | [macos.md](macos.md)                 |
| Linux with root and systemd          | [linux.md](linux.md)                 |
| Linux without root (nix-user-chroot) | [linux-no-root.md](linux-no-root.md) |
| Windows Subsystem for Linux 2        | [wsl.md](wsl.md)                     |
| NixOS                                | [nixos.md](nixos.md)                 |

After the first switch: [Secrets](secrets.md), then the optional
[Linux extras](linux-extras.md).

## What you need first

- **A consumer flake**: your own flake that imports `nix-atelier` and holds
  your `atelier.identity` and one Config per Host. Nothing on any page
  clones nix-atelier itself: it is a flake input, and the dotfiles it links
  arrive as pinned inputs of it. Scaffold the consumer flake once, on any
  Host, and push it to a private repository of your own:

  ```sh
  mkdir my-config && cd my-config
  nix flake init -t github:cdprice02/nix-atelier
  $EDITOR flake.nix
  git init && git add -A
  ```

  Fill in `atelier.identity` and at least one Config. `username` must match
  your real `$USER` on the target Host: Home Manager refuses to activate
  otherwise. Each Config sets its own `stateVersion`; see the template's
  README.

- **A GitHub account**, used for `gh auth login`, to register the Host's
  SSH key, and to clone your private consumer flake.

- **Your age key** in a password manager, only if a Config sets
  `atelier.features.secrets.file`. See [Secrets](secrets.md).

- **Network access** for the switch itself: it downloads from the Nix cache
  and, on macOS, Homebrew updates its own repositories and casks.
  `just switch <name> --offline` re-applies what is already in the store
  without it.

## Placeholders

| Placeholder      | Meaning                                                                       |
| ---------------- | ----------------------------------------------------------------------------- |
| `<name>`         | A Config's name from your flake (`atelier.configs.<kind>.<name>`)             |
| `<owner>/<repo>` | Your consumer flake's GitHub repository                                       |
| `<key>`          | The part of your identity email before the `@`; the SSH key is `~/.ssh/<key>` |
| `<email>`        | Your `atelier.identity.email`                                                 |

The framework generates `~/.ssh/<key>` itself during activation when it is
missing, and adds the github.com host key to `~/.ssh/known_hosts` when it is
absent. Every page creates both by hand first, because the clone of a private
consumer flake needs them before the first switch.

## The sequence

Every page follows the same order, with its platform's differences:

1. Prerequisites for Nix (macOS: Xcode Command Line Tools).
2. Install Nix, and enable `nix-command` and `flakes` in your user's
   `nix.conf`.
3. `gh auth login`.
4. Create the SSH key, add it to GitHub, trust the github.com host key.
5. Place the age key and validate it, if you use sops.
6. Clone your consumer flake.
7. The first switch. `just` and `nh` are installed by the Config, so the
   first switch cannot use them: macOS runs nix-darwin from the flake, Linux
   calls `nh` through `nix run`. Every later switch is `just switch`.
8. `just doctor`.

CI runs the first switch of the Linux and macOS pages on fresh runners: every
block tagged `sh first-switch` is extracted from the page and executed by
`.github/scripts/first-switch.sh`. Keep the tag on a command when you edit it.

## The vendor install script

The `claude` feature runs the vendor's own install script
(`claude.ai/install.sh`, a `curl | bash`) on first activation, as does any
`atelier.nativeInstallers` entry you declare yourself. This is deliberate:
Nix's rebuild cycle cannot track that release pace. See
`modules/features/claude.nix` and `modules/lib/mk-native-installer.nix` for what
runs, and [SECURITY.md](../../SECURITY.md) for how it is treated for
reporting purposes. Leave the feature disabled to opt out.
