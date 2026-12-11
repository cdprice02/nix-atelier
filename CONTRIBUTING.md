# Contributing

## This repo is a consumable framework, not an edit-in-place config

Two kinds of contributions make sense here, and it helps to know the difference before opening a PR. See [ARCHITECTURE.md](ARCHITECTURE.md) for how the framework itself is put together (the quality bar a change is reviewed against, the compositor model, extension points, the eval-time checks that fail loudly rather than drift silently) before proposing a framework change.

### Consume it for personal preferences

Tool choices, dotfile content, prompt theming, personal modules, your own identity: these belong in your own flake.nix, importing `flakeModules.default`, not in a PR here. PRs that change personal preferences (e.g. "use neovim instead of vim", "add my preferred aliases") won't be accepted. See [docs/options.md](docs/options.md) for how features and your own modules are set per Config, and [templates/default/](templates/default/) for a worked example of Host-specific customization living entirely outside this repo.

### PRs welcome for framework improvements

Improvements to the *framework itself* benefit every adopter and are welcome:

- Bug fixes in activation scripts, module composition, or CI
- Improvements to `lib/flake-module.nix`'s options or `lib/builders.nix`
- New module *patterns* (not personal tool choices)
- Documentation fixes and additions
- CI/lint pipeline improvements

If you're unsure whether something is framework or personal preference, open an issue first.

______________________________________________________________________

## Adapting for your own setup

See the [README's Quick start](README.md#quick-start) and
[docs/setup/](docs/setup/README.md) for the full first-time setup
checklist.

Working inside a clone of this repo itself, to submit a framework
improvement, is different: see "Local validation" below, and note this
repo's own matrix (`parts/configs.nix`) builds placeholder-identity configs to prove
`flakeModules.default` works, not a real Host's config.

______________________________________________________________________

## Local validation

Before opening a PR, run:

```sh
just check      # nix flake check for this system, plus the .#lint package
just docs       # regenerate docs/options.md, tools.md and configs.md
nix fmt         # auto-fixes: nixfmt, statix, deadnix, mdformat
```

`just lint` builds `.#lint` alone: the checks that do not depend on the
system (eval checks, the prose style scan, docs drift, formatting and hooks), as CI's lint
job runs them. `just eval-all` evaluates every Config without building, keeps going past a failing one and lists the count, and
`just --list` shows the rest.

`nix develop` installs the pre-commit hook from git-hooks.nix; the same hook
set runs in CI as a check, so a hook-free `just check` is equivalent.

CI runs the same checks (see `.github/workflows/check.yml`) plus full builds
for every Config, but full builds only run on push to `main` or manual
dispatch, not on every PR. A green `just check` locally is close to, but not
identical to, full CI coverage.

Every CI job reads the public `nix-atelier` Cachix cache
(<https://nix-atelier.cachix.org>), so a build whose closure CI has already
built is downloaded instead of rebuilt. Only the full-build jobs push to it,
and only on a push to `main`, a manual dispatch or a same-repo PR, never on a
fork PR. A fork contributor therefore gets the cache's speed-up but never the
write token: their PR runs read-only, and nothing about their change reaches
the cache.

## Adding a check

Eval-level checks live one file per area under `tests/`, each returning an
attrset of check name to derivation. `tests/default.nix` lists the files
explicitly; a check name defined twice fails evaluation. A new feature needs
no check of its own: `tests/features.nix` covers every declaration.

1. Pick the area file (or add a new one and list it in `tests/default.nix`).
   One file per area, each an attrset of checks:

   - `schema.nix`: `flakeModules.default` (schema, dispatch, identity,
     option descriptions)
   - `features.nix`: the feature contract for every declaration, and each
     feature's own behaviour
   - `gui.nix`: the desktop, default browser and darwin apps
   - `secrets.nix`: the sops translation
   - `doctor.nix`: the runtime doctor, run against stubs
   - `template.nix`: the consumer template and its eval script
   - `nmt/`: rendered-output checks; `nmt/default.nix` is the one place
     instances are registered

   Exceptions, each with its own file: `style.nix` (repo prose rules; its
   path is exempt from its own scan), `hygiene.nix` (repo-structure rules that
   belong to no feature: the tool reference and the Home Manager lookup
   owner) and `tmux-sessionizer.nix` (runs a packaged script against a real
   tmux server). `identity.nix`, `fixtures.nix` and `mk-eval-check.nix` are
   shared helpers, not checks. An area with both system-independent and
   per-system checks returns `{ lint; perSystem; }` and is listed under
   `splitFiles` in `tests/default.nix`.

   An attribute name is its derivation name; `tests/default.nix` rejects a
   check that disagrees.

2. Add an entry built with `mkEvalCheck`, one named boolean per fact:

   ```nix
   my-check = mkEvalCheck "my-check" {
     tmux-enabled-by-default = cfg.programs.tmux.enable;
     tmux-excluded-on-request = !other.programs.tmux.enable;
   };
   ```

3. Take what you need from the shared arguments (`builders`, `testIdentity`,
   `pkgs`, `lib`, ...) in the file's header; extend the call in
   `parts/checks.nix` only for something new.

Every condition is evaluated, so one failing fact never hides another: the
build fails with a log naming each false condition. Rendered-output checks
belong in `tests/nmt/` instead.

______________________________________________________________________

## Verifying large refactors

For a change that's supposed to be behavior-preserving (a mechanism reorganization, not a functional change), `nix eval`'s output is a stronger check than "does it still build": capture every Config's `drvPath` before the change (`nix eval --raw .#<kind>.<name>.<attr>.drvPath` per Config; `just eval-all` only checks that each evaluates), make the change, capture again, and diff. Any Config whose `drvPath` changed needs an explanation: either it's a real, intended behavior change, or the refactor wasn't actually behavior-preserving. This isn't a blanket CI gate (ordinary commits are *supposed* to change `drvPath`s), just a manual technique worth reaching for on big refactors specifically. A disposable `git worktree add <tmp-dir> <pre-change-commit>` is safer than `git stash` for getting a clean baseline when there's a lot of already-pending uncommitted work.

______________________________________________________________________

## PR standards

- One concern per PR
- Conventional commit message: `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `ci:`, `chore:`; a change a consumer can see is never `refactor:`, `docs:` or `chore:`
- All CI checks green before requesting review
- Update docs if the change affects setup, option behaviour, or module composition; generated references come from `just docs`, never by hand
- Add an ADR in `docs/adr/` only for a decision that is hard to reverse, surprising without context, and chosen over real alternatives

## Reporting issues

For framework bugs or feature ideas, open an issue using the appropriate template. Personal config questions are better suited for your own Consumer flake or a Nix community forum like [discourse.nixos.org](https://discourse.nixos.org).

## Maintainers

### Releases and versioning

A release marks a meaningful milestone, not a schedule: there's no fixed
cadence, and not every merged PR needs one. When a tag goes out, the GitHub
Release carries the substance and `CHANGELOG.md` gets one line linking it.
Pushing a `v*` tag runs `.github/workflows/release.yml`, which creates the
Release with generated notes and opens a PR adding that line; an annotated
tag's message subject is `vX.Y.Z: name`, or just `vX.Y.Z` for an unnamed
release, and the name becomes the release's.
Before tagging, `nix run .#demo` re-records the README's `docs/assets/nh-switch.gif`
from the release commit; commit it if the diff it shows has changed.

Version numbers follow semver against `flakeModules.default`'s public contract,
since that contract is the thing consumers actually depend on:

- **Major**: a breaking change to the flake module's options, or to what an
  `atelier.configs.home`/`.darwin`/`.nixos` entry accepts (a field renamed or
  removed, a required field added, changed default behavior for an existing
  field).
- **Minor**: a new capability that doesn't break an existing consumer's
  flake (a new config kind, a new `atelier.*` option, a new
  feature added to `full`).
- **Patch**: a fix that doesn't change the schema at all.

### Repository secrets

Two. `AUTOMATION_PR_TOKEN` is one PAT that opens every automation PR: the
weekly `flake.lock` update, the release CHANGELOG line, and (in consumer
repos from the template) the nix-atelier pin bump. `CACHIX_AUTH_TOKEN` lets
the full-build jobs push to the `nix-atelier` cache:

| Secret                | Why                                                                                                                                                                                                                         |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `AUTOMATION_PR_TOKEN` | Fine-grained PAT, this repo only, **Contents: read/write** + **Pull requests: read/write**. Set an expiry and rotate it before then. Used by `.github/workflows/update-flake-lock.yml` and `.github/workflows/release.yml`. |
| `CACHIX_AUTH_TOKEN`   | Write token for the `nix-atelier` cache only, passed to `.github/actions/setup-nix` by the build jobs in `.github/workflows/check.yml`.                                                                                     |

GitHub does not raise workflow-triggering events for actions taken with the
default `GITHUB_TOKEN`, so a PR opened with it receives **no CI at all**. The
lock-update workflow therefore fails when the secret is absent, rather than
opening a PR that looks reviewable but was tested by nothing. The release
workflow uses the same secret for its CHANGELOG PR.

To rotate `CACHIX_AUTH_TOKEN`, generate a new write token for the cache in the
Cachix dashboard, replace the repository secret of the same name, then revoke
the old token. Signing is managed by Cachix, so there is no key to rotate.

Nothing else in CI needs a secret; `GITHUB_TOKEN` covers the rest.
