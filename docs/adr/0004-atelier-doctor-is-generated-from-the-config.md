---
status: accepted
---

# atelier-doctor is generated from the config

`atelier-doctor` reports where a machine has drifted from its config: a
checkout that is missing, off the rev the config pins, or dirty, and links
into the checkout that no longer resolve. The framework generates it per
config (`lib/mkDoctor.nix`, installed by `modules/doctor.nix` on every config,
servers included) from the options that set the machine up: `checkoutPath`,
the framework's own flake rev, and the links each feature module declares in
`atelier.doctor.checkoutLinks` beside the symlink or include itself. A link
the framework adds is checked because it was declared, not because someone
remembered to extend a checker, so the doctor cannot drift from what the
framework wires.

Checks are entries of `atelier.doctor.checks`, each a shell body that reports
findings with `problem "message"`. The runner prints one line per finding and
exits non-zero if there were any, so a new check is one entry.

## Considered Options

- **A static script in the repo**: has to rediscover the checkout path, the
  pin, and the link list from outside the config, and goes stale each time a
  feature adds or moves a link.
- **Home Manager activation assertions**: run only at switch time, so they
  cannot report drift that happens between switches (a checkout moved to
  another tag, a deleted submodule).

## Consequences

- The pinned rev is the flake input's `rev`. A config built from a dirty tree
  has none, and the doctor then skips the rev check and says so.
- Submodule state is ignored when judging the checkout dirty:
  `submoduleOverrides` puts submodules on a private branch on purpose.
- The online checks (token validity and expiry, which only the service can
  report) run by default, because a token that quietly expired is the failure
  doctor exists to surface. `--offline` skips them for a run and
  `atelier.doctor.online.enable = false` for a machine. Each service has a
  URL and token-variable option; a service with no URL (GitLab and Jira
  default to none, so no host is named in this public repo) or an unset
  variable is skipped quietly. Tokens are read from the environment, handed
  to curl on stdin, and never printed.
- Jira's expiry comes from the PAT listing, which does not say which entry
  is the token in use, so the soonest expiry is reported; if the listing is
  unavailable only validity is checked.
- A config that drops a feature (`features.exclude`) drops that feature's
  links from the doctor with it.
