# nix-atelier

A framework a consumer flake imports to build a reproducible dev environment for each of its **Hosts**.

## Language

**Config**:
One entry in a **Consumer flake**, built for one **Host** and one user, and switched to as a unit. Its **Tier** and **Feature** settings decide what it installs.
_Avoid_: Profile, machine entry, host config

**Host**:
The hardware (or virtual machine) a **Config** runs on, which fixes its platform: macOS, Linux, WSL2 or NixOS.
_Avoid_: Machine, node, box

**Feature**:
One self-contained capability a **Config** can switch on or off, such as a language toolchain or a terminal multiplexer. Each is declared once and owns everything it needs.
_Avoid_: Module, plugin, package, extra

**Tier**:
A named default for which **Features** are on: `minimal` turns none on, `full` turns on every one that is not opt-in. A **Config**'s own **Feature** settings win over its tier.
_Avoid_: Profile, level, preset

**Identity**:
The name, email and signing details shared by a **Consumer flake**'s **Configs**, which any **Config** can override.
_Avoid_: User info, credentials

**Dotfiles**:
Configuration trees (editor, shell assistant, skills) linked into the user's home from a pinned source, which a **Config** can point at a local clone for live editing.
_Avoid_: Config repos, checkouts

**Doctor**:
The runtime check script generated for a **Config** that reports where a **Host** has drifted from it. It covers only what is knowable on the running machine.
_Avoid_: Linter, healthcheck

**Setup sequence**:
The ordered steps for one platform that take a fresh **Host** to a working **Config** and a clean **Doctor** report.
_Avoid_: Bootstrap, install guide

**Consumer flake**:
A user's own flake that imports nix-atelier, sets an **Identity** and declares one **Config** per **Host**. Private data lives here, never in nix-atelier.
_Avoid_: Fork, user repo, downstream

**Template**:
The starting **Consumer flake** that nix-atelier ships for a user to scaffold their own.
_Avoid_: Example, starter

**Always-on base**:
The modules every **Config** gets whatever its **Tier**: shell, SSH, git identity, baseline packages, editor defaults, PATH policy, native installers, the **Doctor**, **Dotfiles** and the activation failure report.
_Avoid_: Core tier, default modules

**System half**:
The nix-darwin or NixOS part of a **Feature**, applied only while the Home Manager user has the **Feature** on, for what a user-level module cannot do (a Homebrew cask, a system service).
_Avoid_: System module (a **Consumer flake**'s own `systemModules` are different)

**Native installer**:
A vendor install script run at activation for a tool Nix cannot track, checked against a pinned hash when the **Config** gives one.
_Avoid_: Bootstrap script, curl-bash

**Dogfood Config**:
A **Config** this repo builds from its own placeholder **Identity** to prove the flake module works. It is never a list a consumer adds a **Host** to.
_Avoid_: Example config, test config
