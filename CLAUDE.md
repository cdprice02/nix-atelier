# CLAUDE.md

A Nix framework consumed through `flakeModules.default`, never forked. Read
[ARCHITECTURE.md](ARCHITECTURE.md) before a structural change: it holds the
design and the quality bar every change is reviewed against. Names follow
[GLOSSARY.md](GLOSSARY.md): Config, Host, Feature, Tier. The code and the
generated references are the source of truth, so look there before asking.

## Public repo

Nothing here may name an employer, a work hostname, a private repository or a
token value. Host-specific and private data belongs in the consumer's own
flake, never in this repo.

## Before saying done

- `just check` passes: it is `nix flake check` for this system plus the
  system-independent `.#lint` package (formatting, style, docs drift, eval checks). Run
  `just --list` for the rest of the interface.
- `just docs` regenerates `docs/options.md`, `docs/tools.md` and
  `docs/configs.md`. Edit the option description, package metadata or
  `parts/docs/configs.nix`, then regenerate; the `docs-drift` check fails on a
  hand edit.
- A new check goes in the matching `tests/<area>.nix`; recipe in
  [CONTRIBUTING.md](CONTRIBUTING.md#adding-a-check).

## Rules that fail evaluation or CI

- Update the home-manager and nix-darwin inputs together with `just update`,
  never `nix flake update <input>`: `checkReleasePair` throws on a mismatch.
- No `--impure`: this repo's own configs use a placeholder identity.
- No spaced double-hyphen dashes or em-dashes in prose, and no change history
  in comments ("previously", "no longer", version or issue numbers, also when
  the phrase wraps onto the next comment line); `tests/style.nix` rejects all
  of these. CHANGELOG and the ADRs are exempt.
- Entering `nix develop` installs the pre-commit hook into the checkout; in a
  shared git directory run checks with `nix build .#lint` instead.
- An option's description is rendered into the reference; a missing one fails
  `option-descriptions`.
- `modules/features/tmux.nix` is the only owner of `programs.tmux`.

## Decisions to read first

[docs/adr/](docs/adr/) records hard-to-reverse choices: rustup owns Rust
toolchains outside the store, Intel Macs are dropped, and the doctor checks
runtime facts only.
