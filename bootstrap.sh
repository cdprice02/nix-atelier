#!/bin/sh
# Bring a fresh machine to a first nix-atelier switch.
#
#   curl -fsSL https://raw.githubusercontent.com/cdprice02/nix-atelier/<tag>/bootstrap.sh \
#     | sh -s -- --config <name> (--repo <owner/name> | --from <path>) [-- <nh build args>]
#
# Run it from a pinned tag, never main. POSIX sh on purpose: it runs before
# Nix and before any shell config exists, so it cannot assume bash or zsh.
#
# Exit codes: 0 done, 1 error, 2 stopped for a manual step (rerun afterwards).
#
# Test seams, not user options: ATELIER_URL and ATELIER_REF replace the
# nix-atelier clone source and ref (CI has no tag for the commit under test).

set -eu

ATELIER_URL=${ATELIER_URL:-https://github.com/cdprice02/nix-atelier.git}
ATELIER_REF=${ATELIER_REF:-}
CHECKOUT="$HOME/.nix-atelier"
NUC_VERSION=1.2.2

CONFIG=""
REPO=""
FROM=""
PASSTHROUGH=""
OS=""
INSTALL=""
CHROOT=""
TMP=""

say() { printf 'bootstrap: %s\n' "$*"; }
die() {
  printf 'bootstrap: error: %s\n' "$*" >&2
  exit 1
}
stop() {
  printf '\nbootstrap: stopping: %s\n' "$1" >&2
  shift
  printf '%s\n' "$@" >&2
  printf '\nRerun the same command to continue.\n' >&2
  exit 2
}

usage() {
  cat <<'EOF'
Usage: bootstrap.sh --config <name> (--repo <owner/name> | --from <path>) [-- <nh build args>]

  --config <name>     config to switch to; required, never guessed
  --repo <owner/name> fetch your config flake with gh (HTTPS device login)
  --from <path>       use a flake already on this machine; no GitHub login
  --                  everything after goes to nh's build, e.g. --override-input
  -h, --help          show this help
EOF
}

parse_args() {
  while [ $# -gt 0 ]; do
    case $1 in
    --config | --repo | --from)
      [ $# -ge 2 ] || die "$1 needs a value"
      case $1 in
      --config) CONFIG=$2 ;;
      --repo) REPO=$2 ;;
      --from) FROM=$2 ;;
      esac
      shift 2
      ;;
    --config=* | --repo=* | --from=*)
      case $1 in
      --config=*) CONFIG=${1#*=} ;;
      --repo=*) REPO=${1#*=} ;;
      --from=*) FROM=${1#*=} ;;
      esac
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    --)
      shift
      PASSTHROUGH=$*
      break
      ;;
    *)
      usage >&2
      die "unknown argument: $1"
      ;;
    esac
  done
  [ -n "$CONFIG" ] || {
    usage >&2
    die "--config is required"
  }
  if [ -n "$REPO" ] && [ -n "$FROM" ]; then
    die "--repo and --from are mutually exclusive"
  fi
  if [ -z "$REPO" ] && [ -z "$FROM" ]; then
    usage >&2
    die "one of --repo or --from is required"
  fi
  if [ -n "$REPO" ]; then
    case $REPO in
    */*) ;;
    *) die "--repo expects owner/name, got: $REPO" ;;
    esac
  fi
  if [ -n "$FROM" ]; then
    [ -f "$FROM/flake.nix" ] || die "--from: no flake.nix in $FROM"
  fi
}

# Sets OS to darwin, nixos or linux, and INSTALL to how Nix gets installed
# when it is missing: daemon, single, chroot, or none (NixOS).
detect_os() {
  case $(uname -s) in
  Darwin)
    OS=darwin
    INSTALL=daemon
    ;;
  Linux)
    if [ -e /etc/NIXOS ] || grep -qs '^ID=nixos' /etc/os-release; then
      OS=nixos
      INSTALL=none
    else
      OS=linux
      if ! command -v sudo >/dev/null 2>&1; then
        INSTALL=chroot
      elif [ -d /run/systemd/system ]; then
        INSTALL=daemon
      else
        # Root but no systemd (a container, WSL2 without systemd): a
        # daemon install has nothing to supervise it.
        INSTALL=single
      fi
    fi
    ;;
  MINGW* | MSYS* | CYGWIN*)
    die "Windows is not supported directly. Install WSL2 (wsl --install), open the Linux shell, and run this there."
    ;;
  *) die "unsupported OS: $(uname -s)" ;;
  esac
  [ "$(id -u)" -ne 0 ] || die "run as your own user, not root: the config's username must match \$USER, and root is reached through sudo"
}

enable_flakes() {
  NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG
}experimental-features = nix-command flakes"
  export NIX_CONFIG
}

load_nix() {
  for f in /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh \
    "$HOME/.nix-profile/etc/profile.d/nix.sh"; do
    if [ -r "$f" ]; then
      set +u
      # shellcheck disable=SC1090
      . "$f"
      set -u
    fi
  done
}

# Under nix-user-chroot every Nix-dependent command has to run inside the
# chroot, so they all go through this.
nixrun() {
  if [ -n "$CHROOT" ]; then
    "$CHROOT" "$HOME/.nix" env "PATH=$HOME/.nix-profile/bin:$PATH" "NIX_CONFIG=$NIX_CONFIG" "$@"
  else
    "$@"
  fi
}

find_nuc() {
  if command -v nix-user-chroot >/dev/null 2>&1; then
    command -v nix-user-chroot
  elif [ -x "$HOME/.local/bin/nix-user-chroot" ]; then
    printf '%s\n' "$HOME/.local/bin/nix-user-chroot"
  fi
}

fetch_installer() {
  curl -fsSL https://nixos.org/nix/install -o "$TMP/nix-install" || die "could not download the Nix installer"
}

install_nix() {
  if command -v nix >/dev/null 2>&1; then
    say "Nix already installed: skipping install"
    return
  fi
  # A chroot install from an earlier run: ~/.nix-profile dangles on the host.
  if [ -L "$HOME/.nix-profile" ] && [ ! -d /nix/store ]; then
    CHROOT=$(find_nuc)
    if [ -n "$CHROOT" ]; then
      say "Nix already installed under nix-user-chroot: skipping install"
      return
    fi
  fi
  case $INSTALL in
  none) die "NixOS without a nix command on PATH: something is wrong with this system" ;;
  daemon)
    say "installing Nix (multi-user, upstream installer)"
    fetch_installer
    sh "$TMP/nix-install" --daemon
    ;;
  single)
    say "installing Nix (single-user: no systemd here)"
    fetch_installer
    sh "$TMP/nix-install" --no-daemon
    ;;
  chroot) install_nix_chroot ;;
  esac
  load_nix
  command -v nix >/dev/null 2>&1 || die "Nix installed but is not on PATH; open a new shell and rerun"
}

install_nix_chroot() {
  say "no sudo: installing Nix under nix-user-chroot in ~/.nix"
  case $(uname -m) in
  x86_64 | aarch64) _arch=$(uname -m) ;;
  *) die "nix-user-chroot has no build for $(uname -m)" ;;
  esac
  CHROOT=$(find_nuc)
  if [ -z "$CHROOT" ]; then
    mkdir -p "$HOME/.local/bin"
    curl -fsSL -o "$HOME/.local/bin/nix-user-chroot" \
      "https://github.com/nix-community/nix-user-chroot/releases/download/$NUC_VERSION/nix-user-chroot-bin-$NUC_VERSION-$_arch-unknown-linux-musl" ||
      die "could not download nix-user-chroot"
    chmod +x "$HOME/.local/bin/nix-user-chroot"
    CHROOT="$HOME/.local/bin/nix-user-chroot"
  fi
  mkdir -p "$HOME/.nix"
  fetch_installer
  "$CHROOT" "$HOME/.nix" sh "$TMP/nix-install" --no-daemon ||
    die "nix-user-chroot could not run: it needs unprivileged user namespaces, which this host may disable"
}

git_cmd() {
  if command -v git >/dev/null 2>&1; then
    git "$@"
  else
    nixrun nix run nixpkgs#git -- "$@"
  fi
}

gh_cmd() {
  if command -v gh >/dev/null 2>&1; then
    gh "$@"
  else
    nixrun nix run nixpkgs#gh -- "$@"
  fi
}

# Sets FLAKE_DIR to the consumer flake.
get_consumer() {
  if [ -n "$FROM" ]; then
    FLAKE_DIR=$(cd "$FROM" && pwd)
    say "using the flake at $FLAKE_DIR"
    return
  fi
  FLAKE_DIR="$HOME/${REPO#*/}"
  if [ -d "$FLAKE_DIR/.git" ]; then
    say "$FLAKE_DIR already cloned: skipping"
    return
  fi
  if ! gh_cmd auth status >/dev/null 2>&1; then
    say "logging in to GitHub over HTTPS (device flow; no SSH key needed yet)"
    # Piped from curl, stdin is the script, so the prompts need the terminal.
    gh_cmd auth login --hostname github.com --git-protocol https --web </dev/tty ||
      die "gh auth login failed"
  fi
  gh_cmd auth setup-git
  gh_cmd repo clone "$REPO" "$FLAKE_DIR" || die "could not clone $REPO"
}

# Prints the ref of nix-atelier the consumer pins: its tag if tagged, else
# the locked revision, else nothing.
pinned_ref() {
  [ -f "$FLAKE_DIR/flake.lock" ] || return 0
  # shellcheck disable=SC2016
  ATELIER_LOCK_DIR=$FLAKE_DIR nixrun nix eval --impure --raw --expr '
    let
      l = builtins.fromJSON (builtins.readFile (builtins.getEnv "ATELIER_LOCK_DIR" + "/flake.lock"));
      k = l.nodes.root.inputs."nix-atelier" or null;
      n = if builtins.isString k then l.nodes.${k} else null;
      ref = if n == null then "" else n.original.ref or "";
    in
      if n == null then ""
      else if builtins.match "v[0-9].*" ref != null then ref
      else n.locked.rev or ""
  ' 2>/dev/null || true
}

# The submodules are SSH URLs, which need a key this machine does not have
# yet, so every git call here rewrites them to HTTPS for the run only.
atelier_git() {
  git_cmd -c url.https://github.com/.insteadOf=git@github.com: \
    -c url.https://github.com/.insteadOf=ssh://git@github.com/ "$@"
}

get_atelier() {
  _ref=${ATELIER_REF:-$(pinned_ref)}
  if [ -z "$_ref" ]; then
    say "warning: $FLAKE_DIR pins no nix-atelier tag or revision; using the default branch"
  fi
  if [ ! -d "$CHECKOUT/.git" ]; then
    say "cloning nix-atelier to $CHECKOUT"
    atelier_git clone --recurse-submodules "$ATELIER_URL" "$CHECKOUT" || die "could not clone nix-atelier"
  else
    say "$CHECKOUT already cloned"
    if [ -n "$(git_cmd -C "$CHECKOUT" status --porcelain)" ]; then
      say "warning: $CHECKOUT has local changes; leaving it at its current ref"
      return
    fi
    atelier_git -C "$CHECKOUT" fetch --tags --quiet origin || say "warning: could not fetch; using what is there"
  fi
  if [ -n "$_ref" ]; then
    atelier_git -C "$CHECKOUT" checkout --quiet --detach "$_ref" || die "nix-atelier has no ref $_ref"
  fi
  atelier_git -C "$CHECKOUT" submodule update --init --recursive --quiet || die "submodule update failed"
}

check_age_key() {
  # Commented lines are skipped: the template ships sops examples as comments.
  grep -rhs --include='*.nix' 'sops' "$FLAKE_DIR" | grep -qv '^[[:space:]]*#' || return 0
  _key="${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"
  [ -s "$_key" ] && return 0
  stop "the age key is missing: $_key" \
    "This config uses sops-nix, and the switch cannot decrypt secrets without it." \
    "Copy it from a machine that has one (keep it off GitHub):" \
    "  mkdir -p \"$(dirname "$_key")\" && chmod 700 \"$(dirname "$_key")\"" \
    "  scp <other-machine>:.config/sops/age/keys.txt \"$_key\" && chmod 600 \"$_key\"" \
    "Or generate a new key with age-keygen, and re-encrypt your secrets to its public key."
}

# Moves aside the files nix-darwin refuses to overwrite on a first switch.
move_aside_darwin_files() {
  for f in /etc/nix/nix.conf /etc/bashrc /etc/zshrc; do
    if [ -e "$f" ] && [ ! -e "$f.before-nix-darwin" ]; then
      say "moving $f to $f.before-nix-darwin (nix-darwin manages it from now on)"
      sudo mv "$f" "$f.before-nix-darwin"
    fi
  done
}

# Extra nh build args are word-split on purpose: they are flags and flake refs.
switch_config() {
  say "switching to $CONFIG"
  # shellcheck disable=SC2086
  case $OS in
  darwin)
    if ! command -v darwin-rebuild >/dev/null 2>&1 && [ ! -e /run/current-system/sw/bin/darwin-rebuild ]; then
      # nh's profile step runs under sudo with a reset environment, where
      # root's nix has no flakes until nix-darwin manages nix.conf; the
      # first apply therefore runs nix-darwin straight from the flake.
      move_aside_darwin_files
      (cd "$FLAKE_DIR" && sudo env "NIX_CONFIG=$NIX_CONFIG" nix run nix-darwin -- switch --flake ".#$CONFIG" $PASSTHROUGH)
    else
      nixrun nix run nixpkgs#nh -- darwin switch -H "$CONFIG" "$FLAKE_DIR" ${PASSTHROUGH:+-- $PASSTHROUGH}
    fi
    ;;
  nixos)
    nixrun nix run nixpkgs#nh -- os switch -H "$CONFIG" "$FLAKE_DIR" ${PASSTHROUGH:+-- $PASSTHROUGH}
    ;;
  linux)
    # -b bk: a fresh distro ships .bashrc and .profile, and Home Manager
    # aborts rather than overwrite them.
    nixrun nix run nixpkgs#nh -- home switch -c "$CONFIG" -b bk "$FLAKE_DIR" ${PASSTHROUGH:+-- $PASSTHROUGH}
    ;;
  esac
}

finish() {
  _pubs=$(ls "$HOME"/.ssh/*.pub 2>/dev/null || true)
  printf '\nbootstrap: done. One step is left that only you can do:\n' >&2
  printf 'register the SSH key this switch generated with GitHub, at https://github.com/settings/keys\n' >&2
  if [ -n "$_pubs" ]; then
    printf '%s\n' "$_pubs" | while IFS= read -r p; do
      printf '\n%s\n' "$p"
      cat "$p"
    done
  else
    printf 'No ~/.ssh/*.pub found: check the switch output for the key activation warned about.\n' >&2
  fi
  printf '\nOnce registered, rerun this command so private submodule overlays check out over SSH.\n' >&2
}

main() {
  parse_args "$@"
  detect_os
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  enable_flakes
  load_nix
  install_nix
  get_consumer
  get_atelier
  check_age_key
  switch_config
  finish
}

# Sourcing with ATELIER_BOOTSTRAP_LIB set loads the functions without running.
if [ -z "${ATELIER_BOOTSTRAP_LIB:-}" ]; then
  main "$@"
fi
