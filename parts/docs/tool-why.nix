# One-line notes for the generated docs/tools.md: what a package is here, for
# the first-party and wrapper packages that carry no nixpkgs description, and
# why this framework installs it. Every key must name a package the always-on
# base, a feature or the desktop installs.
{
  atelier-doctor = "The `atelier doctor` health check, built from the enabled features.";
  tmux-sessionizer = "Fuzzy-picks a project directory and creates or attaches a tmux session for it.";
  rust-analyzer = "Runs the default toolchain's rust-analyzer, so it works when a project's pinned toolchain omits the component.";
  vim = "Editor available on every tier, including minimal.";
}
