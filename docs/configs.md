# Configs

Generated from the Configs this repo builds: run `just docs` after adding
a feature or changing a tier.

## Axes

```text
tier    : minimal | full
gui     : false | true
system  : x86_64-linux | aarch64-linux | aarch64-darwin
```

Tiers and the features each turns on:

- `minimal`: no features
- `full`: `bitwarden`, `claude`, `cloud`, `data`, `git-tools`, `k8s`, `lang-node`, `lang-python`, `lang-rust`, `neovim`, `nix-tools`, `qmk`, `shell-tools`, `tailscale`, `tmux`

Opt-in features, in no tier: `nix-index`, `secrets`.

## homeConfigurations

| Config | Tier | GUI | System |
|--------|------|-----|--------|
| `minimal` | `minimal` | no | `x86_64-linux` |
| `minimal-aarch64` | `minimal` | no | `aarch64-linux` |
| `minimal-gui` | `minimal` | yes | `x86_64-linux` |
| `minimal-gui-aarch64` | `minimal` | yes | `aarch64-linux` |
| `full` | `full` | no | `x86_64-linux` |
| `full-aarch64` | `full` | no | `aarch64-linux` |
| `full-gui` | `full` | yes | `x86_64-linux` |
| `full-gui-aarch64` | `full` | yes | `aarch64-linux` |

## darwinConfigurations

| Config | Tier | GUI | System |
|--------|------|-----|--------|
| `full-darwin` | `full` | yes | `aarch64-darwin` |
| `headless-darwin` | `full` | no | `aarch64-darwin` |
