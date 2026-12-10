---
status: accepted
---

# The setup sequence replaces bootstrap.sh

A new machine is set up by following `docs/setup/<platform>.md`, and CI runs
the first switch of the Linux and macOS pages on fresh runners. There is no
bootstrap script.

The script installed Nix, cloned the framework, scaffolded a consumer flake
and switched, branching per OS and install mode. Every branch was code to
keep in step with the docs that described it, and the docs were the thing a
user actually read. Each page now holds the commands themselves, and the
fenced blocks tagged `sh first-switch` are extracted and executed by
`.github/scripts/first-switch.sh`, so the tested commands are the documented
ones.

## Considered Options

- **Keep bootstrap.sh and test it**: two sources for one sequence, and the
  script's flags and environment variables were a second interface to
  document.
- **Replicate the commands in the workflow with a drift check**: the check
  would itself have to parse the docs, so extracting is simpler.

## Consequences

- The first switch needs `just` and `nh` through `nix run`, because the
  Config installs them; every later switch is `just switch`.
- Linux without root, WSL and NixOS pages are not exercised by CI: they need
  an unprivileged chroot, a WSL guest, or a NixOS machine that a hosted runner
  does not offer.
- The jobs scaffold their consumer flake from `templates/default`, so the
  template is covered by the same run.
