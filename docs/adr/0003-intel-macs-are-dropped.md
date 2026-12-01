---
status: accepted
supersedes: ADR-0002
---

# x86_64-darwin is dropped in v5

v5.0.0 removes x86_64-darwin: no config, input, shim or CI job remains, and
every system rides one rolling release pair. ADR 0002 froze x86_64-darwin on
nixpkgs 25.05 as a best-effort stopgap and said it would be dropped in v5,
with no deprecation cycle beyond that record. The one Intel Mac that justified
the freeze is being retired, so the cost no longer buys anything: a second
release pair (`nixpkgs-darwin`, `home-manager-darwin`, `nix-darwin-x86`), a
per-system sops-nix pin, a patched Nix daemon pin, option-name shims for
home-manager 25.05, and Rosetta CI jobs.

An Intel consumer stays on v4.6.0, the last release that supports it. It
keeps 25.05's lack of nixpkgs security fixes there, as ADR 0002 already
stated.

## Considered Options

- **Keep the freeze through v5**: carries the second pair and its shims
  forward for a platform with no remaining user, and holds back changes to
  every rolling system's inputs that would break 25.05.
- **Drop it with a deprecation cycle**: ADR 0002 was that notice, and there is
  nobody left to migrate.

## Consequences

- `x86_64-darwin` leaves `allSystems`; `darwinSystems` is `aarch64-darwin`
  alone, and the repo's own darwin config is named `full-darwin`.
- The rolling `nixpkgs` now sources the formatters (`nix fmt`), so formatter
  versions move with `just update` instead of being held by a pin.
- `just switch` on an Intel Mac refuses with a pointer to v4.6.0.
- A consumer's `mkConfigs` call naming `x86_64-darwin` fails at the schema
  with an unknown-system error, not a silent no-op.
