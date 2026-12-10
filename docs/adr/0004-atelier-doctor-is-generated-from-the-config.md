---
status: accepted
---

# atelier-doctor is generated from the config

`atelier-doctor` reports where a machine has drifted from its config: a
missing native-installer binary, an undecrypted secret, an expired token. The
framework generates it per config (`lib/mkDoctor.nix`, installed by
`modules/doctor.nix` on every config, servers included) from the options that
set the machine up, so the doctor cannot drift from what the framework wires.

Checks are entries of `atelier.doctor.checks`, each a shell body that reports
findings with `problem "message"`. The runner prints one line per finding and
exits non-zero if there were any, so a new check is one entry.

## Considered Options

- **A static script in the repo**: has to rediscover the installers and
  secrets from outside the config, and goes stale each time a feature adds
  or moves one.
- **Home Manager activation assertions**: run only at switch time, so they
  cannot report drift that happens between switches (an expired token, a
  deleted binary).

## Consequences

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
- A config that drops a feature (`atelier.features.<name>.enable = false`) drops that feature's
  checks from the doctor with it.
