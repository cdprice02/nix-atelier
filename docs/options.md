# Options reference

Generated from the option declarations: run `just docs` after changing
a description, type or default.

## Flake module

Set in the consumer's flake through `flakeModules.default`.

### `atelier.configs.darwin`

nix-darwin plus Home Manager Configs.

- Type: attribute set of (submodule)
- Default: `{ }`

### `atelier.configs.darwin.<name>.gui.enable`

Whether this Config has a desktop: selects the platform GUI module and sets `atelier.gui.enable` for Home Manager.

- Type: boolean
- Default: `true`

### `atelier.configs.darwin.<name>.identity`

Fields of atelier.identity to override for this Config only; unset fields keep the flake-level value.

- Type: submodule
- Default: `{ }`

### `atelier.configs.darwin.<name>.identity.email`

Email address; its local part names the SSH key and it builds the GitHub noreply commit email.

- Type: null or string
- Default: `null`

### `atelier.configs.darwin.<name>.identity.github.id`

GitHub numeric user id; without it, commits use the lower-privacy noreply form.

- Type: null or signed integer
- Default: `null`

### `atelier.configs.darwin.<name>.identity.github.user`

GitHub username.

- Type: null or string
- Default: `null`

### `atelier.configs.darwin.<name>.identity.name`

Full name, used for the git commit identity.

- Type: null or string
- Default: `null`

### `atelier.configs.darwin.<name>.identity.username`

Unix username; also the Home Manager users.<username> key on darwin and NixOS.

- Type: null or string
- Default: `null`

### `atelier.configs.darwin.<name>.modules`

Home Manager modules for this Config, after atelier.sharedModules. Set `atelier.*` options here: features, `atelier.tier`, dotfiles.

- Type: list of module
- Default: `[ ]`

### `atelier.configs.darwin.<name>.system`

The platform this Config builds for.

- Type: value "aarch64-darwin" (singular enum)

### `atelier.configs.darwin.<name>.systemModules`

nix-darwin or NixOS system modules for this Config, after atelier.sharedSystemModules.

- Type: list of module
- Default: `[ ]`

### `atelier.configs.home`

Standalone Home Manager Configs, for any supported system.

- Type: attribute set of (submodule)
- Default: `{ }`

### `atelier.configs.home.<name>.gui.enable`

Whether this Config has a desktop: selects the platform GUI module and sets `atelier.gui.enable` for Home Manager.

- Type: boolean
- Default: `false`

### `atelier.configs.home.<name>.identity`

Fields of atelier.identity to override for this Config only; unset fields keep the flake-level value.

- Type: submodule
- Default: `{ }`

### `atelier.configs.home.<name>.identity.email`

Email address; its local part names the SSH key and it builds the GitHub noreply commit email.

- Type: null or string
- Default: `null`

### `atelier.configs.home.<name>.identity.github.id`

GitHub numeric user id; without it, commits use the lower-privacy noreply form.

- Type: null or signed integer
- Default: `null`

### `atelier.configs.home.<name>.identity.github.user`

GitHub username.

- Type: null or string
- Default: `null`

### `atelier.configs.home.<name>.identity.name`

Full name, used for the git commit identity.

- Type: null or string
- Default: `null`

### `atelier.configs.home.<name>.identity.username`

Unix username; also the Home Manager users.<username> key on darwin and NixOS.

- Type: null or string
- Default: `null`

### `atelier.configs.home.<name>.modules`

Home Manager modules for this Config, after atelier.sharedModules. Set `atelier.*` options here: features, `atelier.tier`, dotfiles.

- Type: list of module
- Default: `[ ]`

### `atelier.configs.home.<name>.system`

The platform this Config builds for.

- Type: one of "x86_64-linux", "aarch64-linux", "aarch64-darwin"

### `atelier.configs.nixos`

NixOS plus Home Manager Configs.

- Type: attribute set of (submodule)
- Default: `{ }`

### `atelier.configs.nixos.<name>.gui.enable`

Whether this Config has a desktop: selects the platform GUI module and sets `atelier.gui.enable` for Home Manager.

- Type: boolean
- Default: `false`

### `atelier.configs.nixos.<name>.hardwareModule`

The machine's hardware-configuration.nix.

- Type: module

### `atelier.configs.nixos.<name>.identity`

Fields of atelier.identity to override for this Config only; unset fields keep the flake-level value.

- Type: submodule
- Default: `{ }`

### `atelier.configs.nixos.<name>.identity.email`

Email address; its local part names the SSH key and it builds the GitHub noreply commit email.

- Type: null or string
- Default: `null`

### `atelier.configs.nixos.<name>.identity.github.id`

GitHub numeric user id; without it, commits use the lower-privacy noreply form.

- Type: null or signed integer
- Default: `null`

### `atelier.configs.nixos.<name>.identity.github.user`

GitHub username.

- Type: null or string
- Default: `null`

### `atelier.configs.nixos.<name>.identity.name`

Full name, used for the git commit identity.

- Type: null or string
- Default: `null`

### `atelier.configs.nixos.<name>.identity.username`

Unix username; also the Home Manager users.<username> key on darwin and NixOS.

- Type: null or string
- Default: `null`

### `atelier.configs.nixos.<name>.modules`

Home Manager modules for this Config, after atelier.sharedModules. Set `atelier.*` options here: features, `atelier.tier`, dotfiles.

- Type: list of module
- Default: `[ ]`

### `atelier.configs.nixos.<name>.system`

The platform this Config builds for.

- Type: one of "x86_64-linux", "aarch64-linux"

### `atelier.configs.nixos.<name>.systemModules`

nix-darwin or NixOS system modules for this Config, after atelier.sharedSystemModules.

- Type: list of module
- Default: `[ ]`

### `atelier.identity`

Who you are, shared by every Config: threaded into every module as the `user` argument. A Config can override single fields with its own `identity`.

- Type: submodule
- Default: `{ }`

### `atelier.identity.email`

Email address; its local part names the SSH key and it builds the GitHub noreply commit email.

- Type: null or string
- Default: `null`

### `atelier.identity.github.id`

GitHub numeric user id; without it, commits use the lower-privacy noreply form.

- Type: null or signed integer
- Default: `null`

### `atelier.identity.github.user`

GitHub username.

- Type: null or string
- Default: `null`

### `atelier.identity.name`

Full name, used for the git commit identity.

- Type: null or string
- Default: `null`

### `atelier.identity.username`

Unix username; also the Home Manager users.<username> key on darwin and NixOS.

- Type: null or string
- Default: `null`

### `atelier.sharedModules`

Home Manager modules added to every Config of every kind, before the Config's own `modules`.

- Type: list of module
- Default: `[ ]`

### `atelier.sharedSystemModules`

System modules added to every darwin and NixOS Config, before the Config's own `systemModules`.

- Type: list of module
- Default: `[ ]`


## Home Manager

Set per Config in `atelier.sharedModules` or a Config's `modules`. Read from the broadest Config, so every feature's options appear.

### `atelier.doctor.checks`

Extra checks, keyed by name. Each is a shell function body that calls `problem "message"` once per finding.

- Type: attribute set of strings concatenated with "\n"
- Default: `{ }`

### `atelier.doctor.online.enable`

Whether atelier-doctor asks each configured service if its token is valid and when it expires. `atelier-doctor --offline` skips these checks for one run.

- Type: boolean
- Default: `true`

### `atelier.doctor.online.github.tokenFile`

File holding the github token. Read before tokenVar, so a secret decrypted to a file needs no exported variable. When neither yields a token the check warns and skips.

- Type: null or string
- Default: the path of the secret named by `tokenVar` in `atelier.features.secrets.secrets` when the feature is enabled and declares one, otherwise `null`

### `atelier.doctor.online.github.tokenVar`

Environment variable holding the github token (the secret name the machine exports). Read when tokenFile has no content.

- Type: string
- Default: `"GITHUB_PERSONAL_ACCESS_TOKEN"`

### `atelier.doctor.online.github.url`

Base URL of the github API, without a trailing slash. Null skips the github token check.

- Type: null or string
- Default: `"https://api.github.com"`

### `atelier.doctor.online.gitlab.tokenFile`

File holding the gitlab token. Read before tokenVar, so a secret decrypted to a file needs no exported variable. When neither yields a token the check warns and skips.

- Type: null or string
- Default: the path of the secret named by `tokenVar` in `atelier.features.secrets.secrets` when the feature is enabled and declares one, otherwise `null`

### `atelier.doctor.online.gitlab.tokenVar`

Environment variable holding the gitlab token (the secret name the machine exports). Read when tokenFile has no content.

- Type: string
- Default: `"GITLAB_ACCESS_TOKEN"`

### `atelier.doctor.online.gitlab.url`

Base URL of the gitlab API, without a trailing slash. Null skips the gitlab token check.

- Type: null or string
- Default: `null`

### `atelier.doctor.online.jira.tokenFile`

File holding the jira token. Read before tokenVar, so a secret decrypted to a file needs no exported variable. When neither yields a token the check warns and skips.

- Type: null or string
- Default: the path of the secret named by `tokenVar` in `atelier.features.secrets.secrets` when the feature is enabled and declares one, otherwise `null`

### `atelier.doctor.online.jira.tokenVar`

Environment variable holding the jira token (the secret name the machine exports). Read when tokenFile has no content.

- Type: string
- Default: `"JIRA_PAT"`

### `atelier.doctor.online.jira.url`

Base URL of the jira API, without a trailing slash. Null skips the jira token check.

- Type: null or string
- Default: `null`

### `atelier.dotfiles`

Config directories linked into the home directory, by name. Entries the enabled features declare take their pinned flake input as the default source; set `source` to edit a local clone instead.

- Type: attribute set of (submodule)
- Default: `{ }`
- Example: `{ nvim.source = "/home/me/repos/nvim-config"; }`

### `atelier.dotfiles.<name>.source`

Directory to link: the pinned flake input by default, or an absolute path to a local clone for live editing. Only a path outside the Nix store is linked live.

- Type: absolute path

### `atelier.dotfiles.<name>.target`

Where the link goes, relative to the home directory.

- Type: string
- Example: `".config/nvim"`

### `atelier.env.caBundle`

System CA bundle that Nix-managed tools are pointed at (SSL_CERT_FILE, NIX_SSL_CERT_FILE, REQUESTS_CA_BUNDLE, NODE_EXTRA_CA_CERTS). The default is the Debian path on Linux/WSL2; set it on hosts that keep the bundle elsewhere (RHEL: /etc/pki/tls/certs/ca-bundle.crt). null on darwin, where Security.framework supplies trust, and null disables the variables everywhere.

- Type: null or string
- Default:

  ```nix
  if pkgs.stdenv.hostPlatform.isDarwin then null else "/etc/ssl/certs/ca-certificates.crt"

  ```

### `atelier.features.bitwarden.enable`

Whether to enable the Bitwarden CLI and, with a GUI, the desktop app.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.claude.configSource`

The claude-config tree linked at `~/.claude`, with the pinned skills input linked into its `skills/` directory by name (the engineering, productivity and atelier buckets, flat). A `skills/<name>` the tree provides itself wins over the input's, and its relative links into a sibling skills checkout are resolved into the store. Swap it for your own repo and keep the skills; set `atelier.dotfiles.claude.source` instead to link a live clone with no composition.

- Type: absolute path
- Default: the pinned `claude-config` flake input

### `atelier.features.claude.enable`

Whether to enable Claude Code and its config.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.claude.obsidianVault`

Absolute path to the Obsidian vault, exported as OBSIDIAN_VAULT for Claude Code's vault skill. null (the default) leaves it unset.

- Type: null or string
- Default: `null`
- Example: `"/home/me/notes"`

### `atelier.features.cloud.aws.profile`

Default AWS_PROFILE for this Host. Left unset by default: a hardcoded default risks a command silently hitting the wrong account.

- Type: null or string
- Default: `null`

### `atelier.features.cloud.enable`

Whether to enable the AWS tooling.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.data.enable`

Whether to enable DuckDB.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.git-tools.enable`

Whether to enable the GitHub and GitLab CLIs and git helpers.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.k8s.enable`

Whether to enable Kubernetes tooling (kubectl, helm, helmfile).

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.lang-node.enable`

Whether to enable Node.js, fnm and bun.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.lang-python.enable`

Whether to enable Python, uv and Jupyter.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.lang-rust.defaultToolchain`

Toolchain `rustup default` points at, used outside any project that pins its own. Must be one of toolchains.

- Type: string
- Default: `"stable"`

### `atelier.features.lang-rust.enable`

Whether to enable rustup toolchains and the cargo tools.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.lang-rust.toolchains`

rustup toolchains lang-rust installs at activation when missing. Never updated on switch: `rustup update` does that. A project's `rust-toolchain.toml` still wins inside that project.

- Type: list of string
- Default:

  ```nix
  [
    "stable"
  ]
  ```
- Example:

  ```nix
  [
    "stable"
    "beta"
    "nightly"
  ]
  ```

### `atelier.features.neovim.enable`

Whether to enable Neovim and the tools its plugins shell out to.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.nix-index.enable`

Whether to enable the prebuilt nix-index database and comma.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.nix-tools.enable`

Whether to enable the Nix language server and formatter.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.qmk.enable`

Whether to enable the QMK keyboard firmware tooling.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.secrets.enable`

Whether to enable sops-nix secret decryption.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.secrets.envFile`

The env file the shells source, relative to the home directory. The feature renders it when enabled with a file; with the feature off it is the manual path. Read-only: every Config sources the same location.

- Type: string
- Default: `".config/secrets/env"`

### `atelier.features.secrets.file`

Absolute path to a real secrets.yaml. Required when the feature is enabled; leave the feature off to keep the manual ~/.config/secrets/env path.

- Type: null or string
- Default: `null`

### `atelier.features.secrets.secrets`

Secrets to decrypt from atelier.features.secrets.file, keyed by their name in that file. Only meaningful when file is set.

- Type: attribute set of (submodule)
- Default: `{ }`
- Example:

  ```nix
  {
    GITHUB_PERSONAL_ACCESS_TOKEN = {
      mode = "export";
    };
    SERVICE_TOKEN = { };
  }
  ```

### `atelier.features.secrets.secrets.<name>.mode`

Where the secret is available. `file`: decrypted to a file of its own (see `path`) for whatever needs it to read; the value is never in a shell environment, so child processes, tmux panes and agents do not inherit it. `export`: also exported as an environment variable from ~/.config/secrets/env in every shell, for a tool that insists on finding it in its environment. ~/.config/secrets/env is rendered whenever atelier.features.secrets.file is set, and holds only the `export` secrets.

- Type: one of "file", "export"
- Default: `"file"`

### `atelier.features.secrets.secrets.<name>.path`

Path of the decrypted file, whatever the mode.

- Type: string

### `atelier.features.secrets.userSystemd`

Whether this Linux host runs a user systemd manager sops-nix can drive. Set false where it can't (nix-user-chroot, containers): activation then runs sops-nix's install script directly, skips Home Manager's systemd steps, and keeps decrypted secrets under $XDG_STATE_HOME instead of $XDG_RUNTIME_DIR. No effect on darwin.

- Type: boolean
- Default: `true`

### `atelier.features.shell-tools.enable`

Whether to enable the everyday shell tools and fonts.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.tailscale.enable`

Whether to enable the Tailscale client.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.tmux.enable`

Whether to enable tmux with session persistence and the project sessionizer.

- Type: boolean
- Default: whether the `atelier.tier` includes this feature, and the system supports it

### `atelier.features.tmux.sshSessions`

ssh host aliases tmux-sessionizer offers as sessions. Each opens a session of that name running `ssh <host>`, falling back to a local shell when ssh exits; new windows and splits in it run the same command. The hosts also get ssh connection multiplexing. The aliases themselves are resolved by ~/.ssh/config, not defined here, and must not contain whitespace.

- Type: list of string matching the pattern [^[:space:]]+
- Default: `[ ]`
- Example:

  ```nix
  [
    "denali"
  ]
  ```

### `atelier.gui.defaultBrowser`

Browser that opens http and https links. The OS file sets the default and
allows a subset: on darwin `duckduckgo`, `chrome`, `firefox`, `safari`; on Linux `chrome` (x86_64-linux only), `chromium`. The first listed that the
system can install is the default. A value the OS cannot install fails
evaluation. Chrome, or chromium where Chrome is not built, is installed
whichever is chosen. On darwin the choice is applied at activation, and
macOS shows a confirmation dialog only when the default actually changes.


- Type: one of "duckduckgo", "chrome", "firefox", "safari", "chromium"

### `atelier.gui.enable`

Whether this Config has a desktop. Features that ship a GUI half install it only when this is set.

- Type: boolean
- Default: `false`

### `atelier.nativeInstallers`

Extra native-installer CLIs (vendor curl-piped install scripts), for tools that aren't in nixpkgs or update too fast for Nix's rebuild cycle to track. The framework has no opinion on what these are.

- Type: list of (submodule)
- Default: `[ ]`

### `atelier.nativeInstallers.*.after`

Home Manager activation steps this installer runs after.

- Type: list of string
- Default:

  ```nix
  [
    "writeBoundary"
  ]
  ```

### `atelier.nativeInstallers.*.aliases`

Shell aliases (zsh and bash) installed with this tool, name to command.

- Type: attribute set of string
- Default: `{ }`
- Example:

  ```nix
  {
    mytool = "mytool --flag";
  }
  ```

### `atelier.nativeInstallers.*.binary`

Name of the installed binary. The installer is skipped when ~/.local/bin/<binary> exists, and the doctor checks that path.

- Type: string

### `atelier.nativeInstallers.*.sha256`

Hex sha256 of the install script. When set, the script is downloaded to a file, verified, and only then run; a mismatch records an activation failure and nothing runs. When null the script is piped into bash unverified, as for vendors whose installer URL is not versioned.

- Type: null or string
- Default: `null`

### `atelier.nativeInstallers.*.url`

URL of the vendor install script.

- Type: string

### `atelier.tier`

Which features are on by default: `minimal` none, `full` every feature that is not opt-in. Each feature's own `atelier.features.<name>.enable` overrides it.

- Type: one of "full", "minimal"
- Default: `"full"`
