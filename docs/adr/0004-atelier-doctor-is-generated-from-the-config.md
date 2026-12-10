---
status: accepted
---

# atelier-doctor checks only what the running machine knows

`atelier-doctor` reports where a machine has drifted from its config: a
missing native-installer binary, an undecrypted secret, an expired token. The
framework generates it per config from the options that set the machine up
(`lib/mkDoctor.nix`, installed by `modules/doctor.nix` on every config), so
the doctor cannot drift from what the framework wires.

A check belongs in the doctor only if the fact is knowable at runtime and
nowhere earlier. A fact knowable at evaluation is an assertion or a flake
check, which fails before anything is switched, never a doctor check.

## Considered Options

- **A static script in the repo**: has to rediscover the installers and
  secrets from outside the config, and goes stale each time a feature adds
  or moves one.
- **Home Manager activation assertions**: run only at switch time, so they
  cannot report drift that happens between switches (an expired token, a
  deleted binary).
- **A doctor that also checks the config itself** (pins, links into a
  checkout): duplicates what evaluation already proves, and reports at the
  wrong time, after the switch instead of before it.

## Consequences

- Checks are entries of `atelier.doctor.checks`, each a shell body reporting
  with `problem "message"`; a new check is one entry.
- The online checks (token validity and expiry, which only the service can
  report) run by default, because a token that quietly expired is the failure
  doctor exists to surface. `--offline` skips them for a run and
  `atelier.doctor.online.enable = false` for a machine. A service with no URL
  (GitLab and Jira default to none, so no host is named in this public repo)
  is skipped quietly.
- A token is read from its file when one resolves, else from the environment,
  and is never printed; with neither the check warns instead of passing.
- A config that drops a feature drops that feature's checks with it.
