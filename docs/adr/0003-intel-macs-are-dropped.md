---
status: accepted
---

# x86_64-darwin is dropped

x86_64-darwin is not supported: no config, input, shim or CI job remains, and
every system rides one rolling release pair. The one Intel Mac that justified
carrying it is retired, so the cost no longer buys anything: a second release
pair (`nixpkgs-darwin`, `home-manager-darwin`, `nix-darwin-x86`), a per-system
sops-nix pin, a patched Nix daemon pin, option-name shims for home-manager
25.05, and Rosetta CI jobs.

An Intel consumer stays on v4.6.0, the last release that supports it. That
release builds against nixpkgs 25.05, which is past its security-support
window, so those machines get no nixpkgs security fixes.

## Considered Options

- **Freeze x86_64-darwin on nixpkgs 25.05, best effort**: the stopgap this
  decision replaces. nixpkgs-unstable dropped x86_64-darwin, and 25.11-darwin
  and later link against macOS 14's libc++, which aborts under dyld on the
  macOS 13 an Intel Mac is capped at, so no newer pair runs on that hardware.
  Freezing carries the second pair and its shims for a platform with no
  remaining user, and holds back changes to the rolling inputs that would
  break 25.05.
- **Hold every system on 25.05 for uniformity**: trades the security of
  every other machine for one platform's constraint.
- **Drop it with a deprecation cycle**: the freeze already served as the
  notice, and there is nobody left to migrate.

## Consequences

- `x86_64-darwin` is absent from the supported systems; the only darwin
  system is `aarch64-darwin`.
- The rolling `nixpkgs` sources the formatters (`nix fmt`), so formatter
  versions move with `just update` instead of being held by a pin.
- A consumer's Config naming `x86_64-darwin` fails at the option type with an
  unknown-system error, not a silent no-op.
