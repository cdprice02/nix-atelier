# Hand-curated tool metadata for the generated docs/tools.md. This is the one
# piece of the docs pipeline that genuinely can't be derived from Nix:
# descriptions/categories/links are human judgment, not facts extractable
# from nixpkgs (its own `meta.description` has no category concept and
# doesn't match this doc's tailored wording). What's no longer hand-written
# is whether this file is complete: the drift check in flake.nix asserts
# every package actually realized somewhere in this config's closures has an
# `entries` match here (or is in one of the two lists below), and vice versa.
#
# `matches` lists realized package identities, resolved the same way the
# drift-checker resolves them: `p.pname or p.name`. Usually a real nixpkgs
# attribute name, but sometimes HM-module-owned (enabling `programs.bash`
# realizes as `bash-interactive`, not `bash`). `key` is the doc heading text,
# independent of `matches`, since one heading sometimes covers several
# realized names and sometimes reads better than the raw realized name
# (`bash-interactive` -> "bash").
{
  entries = [
    # ── Shell ──────────────────────────────────────────────────────────────
    {
      key = "zsh";
      matches = [ "zsh" ];
      category = "Shell";
      description = "Default interactive shell. Configured with completions, aliases, and tool integrations.";
      link = "[zsh.org](https://www.zsh.org)";
    }
    {
      key = "bash";
      matches = [ "bash-interactive" ];
      category = "Shell";
      description = "Fallback shell, configured with the same aliases and Nix init as zsh.";
      link = "[gnu.org/software/bash](https://www.gnu.org/software/bash/)";
    }
    {
      key = "fish";
      matches = [ "fish" ];
      category = "Shell";
      description = "Available alongside zsh/bash with fzf/zoxide integration; not set as anyone's login shell in this config.";
      link = "[fishshell.com](https://fishshell.com)";
    }
    {
      key = "caret";
      matches = [ "caret" ];
      category = "Shell";
      description = "Zero-subprocess cross-shell prompt: directory, git branch, exit-status arrow. No per-render fork/exec (unlike starship/oh-my-posh).";
      link = "[github.com/cdprice02/caret](https://github.com/cdprice02/caret)";
    }
    {
      key = "zoxide";
      matches = [ "zoxide" ];
      category = "Shell";
      description = "Smarter `cd`: learns your most-used directories; `z <partial>` jumps instantly.";
      link = "[github.com/ajeetdsouza/zoxide](https://github.com/ajeetdsouza/zoxide)";
    }
    {
      key = "fzf";
      matches = [ "fzf" ];
      category = "Shell";
      description = "General-purpose fuzzy finder; powers Ctrl-T (file), Ctrl-R (history, native widget), and Alt-C (directory).";
      link = "[github.com/junegunn/fzf](https://github.com/junegunn/fzf)";
    }

    # ── CLI Utilities ──────────────────────────────────────────────────────
    {
      key = "ripgrep (`rg`)";
      matches = [ "ripgrep" ];
      category = "CLI Utilities";
      description = "Fast recursive search, respects `.gitignore`, drops in for grep.";
      link = "[github.com/BurntSushi/ripgrep](https://github.com/BurntSushi/ripgrep)";
    }
    {
      key = "fd";
      matches = [ "fd" ];
      category = "CLI Utilities";
      description = "Fast and user-friendly `find` replacement.";
      link = "[github.com/sharkdp/fd](https://github.com/sharkdp/fd)";
    }
    {
      key = "bat";
      matches = [ "bat" ];
      category = "CLI Utilities";
      description = "`cat` with syntax highlighting, line numbers, and git diff indicators.";
      link = "[github.com/sharkdp/bat](https://github.com/sharkdp/bat)";
    }
    {
      key = "eza";
      matches = [ "eza" ];
      category = "CLI Utilities";
      description = "Modern `ls` replacement with color, icons, and tree view.";
      link = "[eza.rocks](https://eza.rocks)";
    }
    {
      key = "delta";
      matches = [ "delta" ];
      category = "CLI Utilities";
      description = "Syntax-highlighted diff viewer; used by git as the default pager.";
      link = "[github.com/dandavison/delta](https://github.com/dandavison/delta)";
    }
    {
      key = "btop";
      matches = [ "btop" ];
      category = "CLI Utilities";
      description = "Resource monitor (CPU, memory, disk, network) with a clean TUI.";
      link = "[github.com/aristocratos/btop](https://github.com/aristocratos/btop)";
    }
    {
      key = "lazygit";
      matches = [ "lazygit" ];
      category = "CLI Utilities";
      description = "TUI git client: stage hunks, rebase interactively, manage branches visually.";
      link = "[github.com/jesseduffield/lazygit](https://github.com/jesseduffield/lazygit)";
    }
    {
      key = "jq";
      matches = [ "jq" ];
      category = "CLI Utilities";
      description = "JSON processor and query language for the command line.";
      link = "[jqlang.org](https://jqlang.org)";
    }
    {
      key = "yq";
      matches = [ "yq-go" ];
      category = "CLI Utilities";
      description = "YAML, JSON and TOML processor with jq-like syntax (the Go yq).";
      link = "[github.com/mikefarah/yq](https://github.com/mikefarah/yq)";
    }
    {
      key = "wget";
      matches = [ "wget" ];
      category = "CLI Utilities";
      description = "Non-interactive network downloader.";
      link = "[gnu.org/software/wget](https://www.gnu.org/software/wget/)";
    }
    {
      key = "fastfetch";
      matches = [ "fastfetch" ];
      category = "CLI Utilities";
      description = "System info display for terminal screenshots. Actively maintained replacement for the archived neofetch.";
      link = "[github.com/fastfetch-cli/fastfetch](https://github.com/fastfetch-cli/fastfetch)";
    }
    {
      key = "hyperfine";
      matches = [ "hyperfine" ];
      category = "CLI Utilities";
      description = "Command-line benchmarking tool: statistically sound timing with warmup runs and outlier detection.";
      link = "[github.com/sharkdp/hyperfine](https://github.com/sharkdp/hyperfine)";
    }
    {
      key = "rsync";
      matches = [ "rsync" ];
      category = "CLI Utilities";
      description = "Fast incremental file transfer/sync over SSH or locally.";
      link = "[rsync.samba.org](https://rsync.samba.org)";
    }
    {
      key = "tree";
      matches = [ "tree" ];
      category = "CLI Utilities";
      description = "Recursive directory listing as an indented tree.";
      link = "[oldmanprogrammer.net/source.php?dir=projects/tree](http://mama.indstate.edu/users/ice/tree/)";
    }
    {
      key = "ncdu";
      matches = [ "ncdu" ];
      category = "CLI Utilities";
      description = "Interactive disk-usage analyzer: navigate directories by size, delete from within the TUI.";
      link = "[dev.yorhel.nl/ncdu](https://dev.yorhel.nl/ncdu)";
    }
    {
      key = "htop";
      matches = [ "htop" ];
      category = "CLI Utilities";
      description = "Interactive process viewer: an ncurses `top` replacement.";
      link = "[htop.dev](https://htop.dev)";
    }

    # ── Editor ─────────────────────────────────────────────────────────────
    {
      key = "neovim";
      matches = [ "neovim" ];
      category = "Editor";
      description = "Daily-driver editor, and `\$EDITOR`/`\$VISUAL` wherever the `neovim` feature is on. Config is the `config/nvim` submodule ([cdprice02/nvim-config](https://github.com/cdprice02/nvim-config)), symlinked to `~/.config/nvim`; plugins are pinned by its own `lazy-lock.json`, while language servers and formatters come from Nix.";
      link = "[neovim.io](https://neovim.io)";
    }
    {
      key = "tree-sitter";
      matches = [ "tree-sitter" ];
      category = "Editor";
      description = "Parser generator CLI. nvim-treesitter's main branch (Neovim 0.12+) needs it to build syntax parsers locally.";
      link = "[tree-sitter.github.io](https://tree-sitter.github.io/tree-sitter/)";
    }
    {
      key = "gcc";
      matches = [ "gcc-wrapper" ];
      category = "Editor";
      description = "C compiler for nvim-treesitter's parsers and telescope-fzf-native. Linux only: macOS already has clang at /usr/bin/cc via the Xcode Command Line Tools, and installing gcc there shadowed it for every `cc` caller on the machine.";
      link = "[gcc.gnu.org](https://gcc.gnu.org)";
    }
    {
      key = "make";
      matches = [ "gnumake" ];
      category = "Editor";
      description = "Builds telescope-fzf-native's native sorter when lazy.nvim installs it.";
      link = "[gnu.org/software/make](https://www.gnu.org/software/make/)";
    }
    {
      key = "basedpyright";
      matches = [ "basedpyright" ];
      category = "Editor";
      description = "Python language server for Neovim (hover, go-to-definition, type checking, inlay hints): the open-source Pyright fork standing in for VS Code's Pylance, with the same settings ported. Ruff's own server handles linting alongside it.";
      link = "[docs.basedpyright.com](https://docs.basedpyright.com)";
    }
    {
      key = "lua-language-server";
      matches = [ "lua-language-server" ];
      category = "Editor";
      description = "Lua language server, for editing the Neovim config itself.";
      link = "[luals.github.io](https://luals.github.io)";
    }
    {
      key = "prettierd";
      matches = [ "prettierd" ];
      category = "Editor";
      description = "Prettier as a background daemon, so format-on-save in Neovim is instant: formats JSON, YAML and Markdown, with VS Code's `quoteProps`/`trailingComma` settings as the default for projects without their own `.prettierrc`.";
      link = "[github.com/fsouza/prettierd](https://github.com/fsouza/prettierd)";
    }
    {
      key = "stylua";
      matches = [ "stylua" ];
      category = "Editor";
      description = "Lua formatter; formats the Neovim config on save.";
      link = "[github.com/JohnnyMorganz/StyLua](https://github.com/JohnnyMorganz/StyLua)";
    }
    {
      key = "shfmt";
      matches = [ "shfmt" ];
      category = "Editor";
      description = "Shell script formatter (bash, POSIX sh), run by Neovim on save.";
      link = "[github.com/mvdan/sh](https://github.com/mvdan/sh)";
    }
    {
      key = "taplo";
      matches = [ "taplo" ];
      category = "Editor";
      description = "TOML formatter and language server for Neovim: formats on save, and validates/completes `pyproject.toml`, `Cargo.toml` and friends against SchemaStore. Replaces VS Code's Even Better TOML.";
      link = "[taplo.tamasfe.dev](https://taplo.tamasfe.dev)";
    }
    {
      key = "vscode-langservers-extracted";
      matches = [ "vscode-langservers-extracted" ];
      category = "Editor";
      description = "VS Code's own JSON, HTML and CSS language servers, extracted for other editors. Neovim uses them with SchemaStore's JSON schemas.";
      link = "[github.com/hrsh7th/vscode-langservers-extracted](https://github.com/hrsh7th/vscode-langservers-extracted)";
    }
    {
      key = "yaml-language-server";
      matches = [ "yaml-language-server" ];
      category = "Editor";
      description = "YAML language server: validation and completion for GitHub workflows, compose files, CI configs and more, against SchemaStore.";
      link = "[github.com/redhat-developer/yaml-language-server](https://github.com/redhat-developer/yaml-language-server)";
    }
    {
      key = "marksman";
      matches = [ "marksman" ];
      category = "Editor";
      description = "Markdown language server: heading/link completion, go-to-definition across wiki-style links, broken-link diagnostics.";
      link = "[github.com/artempyanykh/marksman](https://github.com/artempyanykh/marksman)";
    }
    {
      key = "bash-language-server";
      matches = [ "bash-language-server" ];
      category = "Editor";
      description = "Shell language server for Neovim, including Slurm batch scripts; surfaces shellcheck's lints as diagnostics.";
      link = "[github.com/bash-lsp/bash-language-server](https://github.com/bash-lsp/bash-language-server)";
    }
    {
      key = "shellcheck";
      matches = [ "ShellCheck" ];
      category = "Editor";
      description = "Shell script linter, run by bash-language-server as you edit.";
      link = "[shellcheck.net](https://www.shellcheck.net)";
    }
    {
      key = "clang-tools (`clangd`)";
      matches = [ "clang-tools" ];
      category = "Editor";
      description = "C/C++ language server for Neovim, mainly for QMK keymaps (`qmk generate-compilation-database` gives it the include paths).";
      link = "[clangd.llvm.org](https://clangd.llvm.org)";
    }
    {
      key = "vim";
      matches = [ "vim" ];
      category = "Editor";
      description = "Always-present fallback editor, and `\$EDITOR` on profiles without the `neovim` feature.";
      link = "[vim.org](https://www.vim.org)";
    }
    {
      key = "nixd";
      matches = [ "nixd" ];
      category = "Editor";
      description = "Nix language server: completions, go-to-definition, and diagnostics for editing this repo's own `.nix` files.";
      link = "[github.com/nix-community/nixd](https://github.com/nix-community/nixd)";
    }
    {
      key = "nixfmt-rfc-style";
      # Confirmed directly, not assumed: nixpkgs's `nixfmt-rfc-style`
      # attribute is a real package, but its own `pname` is always literally
      # "nixfmt" -- the attribute name and the
      # realized identity the drift-checker resolves via `p.pname or p.name`
      # are different things here. `nixfmt-rfc-style` itself never appears
      # as a realized name (first attempt used it and the drift check
      # correctly rejected it as never-installed).
      matches = [ "nixfmt" ];
      category = "Editor";
      description = "The official RFC 166 Nix formatter. This repo's `nix fmt` runs it via treefmt (see treefmt.nix), alongside statix/deadnix/mdformat; also on PATH here directly for Claude Code's format-on-edit hook.";
      link = "[github.com/NixOS/nixfmt](https://github.com/NixOS/nixfmt)";
    }

    # ── Data ───────────────────────────────────────────────────────────────
    {
      key = "duckdb";
      matches = [ "duckdb" ];
      category = "Data";
      description = "In-process analytical (OLAP) SQL database: query CSV/Parquet/JSON files directly, no server to run.";
      link = "[duckdb.org](https://duckdb.org)";
    }

    # ── Git ────────────────────────────────────────────────────────────────
    {
      key = "git";
      matches = [ "git" ];
      category = "Git";
      description = "Version control. Configured with delta as the diff pager and gitalias's alias set.";
      link = "[git-scm.com](https://git-scm.com)";
    }
    {
      key = "git-lfs";
      matches = [ "git-lfs" ];
      category = "Git";
      description = "Git extension for versioning large files (models, datasets) outside the main repo.";
      link = "[git-lfs.com](https://git-lfs.com)";
    }
    {
      key = "gh";
      matches = [ "gh" ];
      category = "Git";
      description = "GitHub CLI: PRs, issues, workflows, and repo management from the terminal.";
      link = "[cli.github.com](https://cli.github.com)";
    }
    {
      key = "pre-commit";
      matches = [ "pre-commit" ];
      category = "Git";
      description = "Manages git pre-commit hooks from a declarative `.pre-commit-config.yaml`; `pre-commit install` wires this repo's own hooks.";
      link = "[pre-commit.com](https://pre-commit.com)";
    }
    {
      key = "glab";
      matches = [ "glab" ];
      category = "Git";
      description = "GitLab CLI: MRs, issues, pipelines, and repo management from the terminal.";
      link = "[gitlab.com/gitlab-org/cli](https://gitlab.com/gitlab-org/cli)";
    }
    {
      key = "difftastic";
      matches = [ "difftastic" ];
      category = "Git";
      description = "Structural (AST-aware) diff tool. Wired as an explicit `git difftool -t difftastic`, not the default: works without vscode, so it's available on headless dev profiles too.";
      link = "[github.com/Wilfred/difftastic](https://github.com/Wilfred/difftastic)";
    }
    {
      key = "git-filter-repo";
      matches = [ "git-filter-repo" ];
      category = "Git";
      description = "Rewrites git history: mailmaps, path filtering, blob removal. The supported replacement for `git filter-branch`.";
      link = "[github.com/newren/git-filter-repo](https://github.com/newren/git-filter-repo)";
    }

    # ── Fonts ──────────────────────────────────────────────────────────────
    {
      key = "Fira Code";
      matches = [ "fira-code" ];
      category = "Fonts";
      description = "Monospace font with programming ligatures; used by Alacritty and terminal apps generally.";
      link = "[github.com/tonsky/FiraCode](https://github.com/tonsky/FiraCode)";
    }
    {
      key = "Fira Code Nerd Font";
      matches = [ "nerd-fonts-fira-code" ];
      category = "Fonts";
      description = "Fira Code patched with Nerd Font glyphs (icons, powerline symbols) for terminal UIs that use them.";
      link = "[nerdfonts.com](https://www.nerdfonts.com)";
    }

    # ── Rust ───────────────────────────────────────────────────────────────
    {
      key = "rustup";
      matches = [ "rustup" ];
      category = "Rust";
      description = "Rust toolchain manager: the channels in `atelier.rust.toolchains` (stable by default) are installed at activation when missing, each with `clippy`, `rustfmt`, `rust-src`, and `rust-analyzer`. Its proxies honor a project's `rust-toolchain.toml`; `rustup update` moves the channels forward.";
      link = "[rust-lang.github.io/rustup](https://rust-lang.github.io/rustup/)";
    }
    {
      key = "rust-analyzer";
      matches = [ "rust-analyzer" ];
      category = "Rust";
      description = "Language server, always the `atelier.rust.defaultToolchain` build regardless of what a project pins, so a pin without the rust-analyzer component still gets an editor. Standard library sources come from the project's own toolchain.";
      link = "[rust-analyzer.github.io](https://rust-analyzer.github.io)";
    }
    {
      key = "cargo-edit";
      matches = [ "cargo-edit" ];
      category = "Rust";
      description = "Adds `cargo add`, `cargo rm`, `cargo upgrade` for managing dependencies.";
      link = "[github.com/killercup/cargo-edit](https://github.com/killercup/cargo-edit)";
    }
    {
      key = "watchexec";
      matches = [ "watchexec" ];
      category = "Rust";
      description = "General-purpose file-watcher that reruns any command on change, not limited to cargo; supersedes cargo-watch.";
      link = "[github.com/watchexec/watchexec](https://github.com/watchexec/watchexec)";
    }
    {
      key = "cargo-seek";
      matches = [ "cargo-seek" ];
      category = "Rust";
      description = "Searches crates.io from the terminal and helps pick a dependency version.";
      link = "[github.com/anlumo/cargo-seek](https://github.com/anlumo/cargo-seek)";
    }
    {
      key = "cargo-generate";
      matches = [ "cargo-generate" ];
      category = "Rust";
      description = "Scaffolds a new project from a git-hosted template (`cargo generate --git <repo>`).";
      link = "[github.com/cargo-generate/cargo-generate](https://github.com/cargo-generate/cargo-generate)";
    }
    {
      key = "cargo-shear";
      matches = [ "cargo-shear" ];
      category = "Rust";
      description = "Finds and removes unused dependencies across a Cargo workspace.";
      link = "[github.com/Boshen/cargo-shear](https://github.com/Boshen/cargo-shear)";
    }
    {
      key = "cargo-expand";
      matches = [ "cargo-expand" ];
      category = "Rust";
      description = "Shows the output of macro expansion (`cargo expand`).";
      link = "[github.com/dtolnay/cargo-expand](https://github.com/dtolnay/cargo-expand)";
    }
    {
      key = "cargo-audit";
      matches = [ "cargo-audit" ];
      category = "Rust";
      description = "Audits `Cargo.lock` against the RustSec advisory database.";
      link = "[github.com/rustsec/rustsec](https://github.com/rustsec/rustsec/tree/main/cargo-audit)";
    }
    {
      key = "samply";
      matches = [ "samply" ];
      category = "Rust";
      description = "Command-line CPU profiler; records a Firefox Profiler-compatible trace.";
      link = "[github.com/mstange/samply](https://github.com/mstange/samply)";
    }
    {
      key = "cargo-nextest";
      matches = [ "cargo-nextest" ];
      category = "Rust";
      description = "Next-generation test runner (`cargo nextest run`): faster, better output, per-test isolation.";
      link = "[nexte.st](https://nexte.st)";
    }
    {
      key = "bacon";
      matches = [ "bacon" ];
      category = "Rust";
      description = "Background code checker: reruns `cargo check`/`test`/`clippy` on file change, in a dedicated terminal pane.";
      link = "[github.com/Canop/bacon](https://github.com/Canop/bacon)";
    }

    # ── Node ───────────────────────────────────────────────────────────────
    {
      key = "nodejs";
      matches = [ "nodejs" ];
      category = "Node";
      description = "JavaScript runtime, pinned to Node 24; use fnm for per-project switching.";
      link = "[nodejs.org](https://nodejs.org)";
    }
    {
      key = "pnpm";
      matches = [ "pnpm" ];
      category = "Node";
      description = "Fast, disk-efficient package manager with a content-addressed store.";
      link = "[pnpm.io](https://pnpm.io)";
    }
    {
      key = "fnm";
      matches = [ "fnm" ];
      category = "Node";
      description = "Fast Node version manager: `.nvmrc` auto-switching on `cd`.";
      link = "[github.com/Schniz/fnm](https://github.com/Schniz/fnm)";
    }
    {
      key = "bun";
      matches = [ "bun" ];
      category = "Node";
      description = "Fast all-in-one JavaScript runtime, bundler, and package manager.";
      link = "[bun.sh](https://bun.sh)";
    }

    # ── Python ─────────────────────────────────────────────────────────────
    {
      key = "python3";
      matches = [ "python3" ];
      category = "Python";
      description = "Python interpreter. For project environments use `uv venv`.";
      link = "[python.org](https://www.python.org)";
    }
    {
      key = "uv";
      matches = [ "uv" ];
      category = "Python";
      description = "Extremely fast Python package and project manager; replaces pip, venv, and pip-tools.";
      link = "[docs.astral.sh/uv](https://docs.astral.sh/uv/)";
    }
    {
      key = "jupyterlab (`jupyter-lab`)";
      matches = [ "jupyterlab" ];
      category = "Python";
      description = "Browser-based notebooks for interactive computing and data exploration.";
      link = "[jupyter.org](https://jupyter.org)";
    }
    {
      key = "ipython";
      matches = [ "ipython" ];
      category = "Python";
      description = "Enhanced interactive Python REPL with tab completion and magic commands.";
      link = "[ipython.org](https://ipython.org)";
    }
    {
      key = "jupytext";
      matches = [ "jupytext" ];
      category = "Python";
      description = "Converts Jupyter notebooks to and from plain `# %%` scripts; Neovim opens `.ipynb` files through it, keeping outputs on save.";
      link = "[jupytext.readthedocs.io](https://jupytext.readthedocs.io)";
    }
    {
      key = "ruff";
      matches = [ "ruff" ];
      category = "Python";
      description = "Extremely fast Python linter and formatter, written in Rust; replaces flake8/black/isort.";
      link = "[docs.astral.sh/ruff](https://docs.astral.sh/ruff/)";
    }
    {
      key = "ty";
      matches = [ "ty" ];
      category = "Python";
      description = "Extremely fast Python type checker from Astral (uv/ruff's maintainers); still pre-1.0.";
      link = "[github.com/astral-sh/ty](https://github.com/astral-sh/ty)";
    }
    {
      key = "pixi";
      matches = [ "pixi" ];
      category = "Python";
      description = "Cargo-style project/environment manager (conda-forge + PyPI packages, project-local lockfiles): chosen over conda/mamba for no base-environment management and reproducible lockfiles.";
      link = "[pixi.sh](https://pixi.sh)";
    }

    # ── AWS ────────────────────────────────────────────────────────────────
    {
      key = "awscli2";
      matches = [ "awscli2" ];
      category = "AWS";
      description = "Official AWS CLI v2: interact with all AWS services from the terminal.";
      link = "[docs.aws.amazon.com/cli](https://docs.aws.amazon.com/cli/latest/userguide/)";
    }
    {
      key = "aws-vault";
      matches = [ "aws-vault" ];
      category = "AWS";
      description = "Secure AWS credential storage and session management; wraps the CLI to avoid plaintext credentials.";
      link = "[github.com/99designs/aws-vault](https://github.com/99designs/aws-vault)";
    }
    {
      key = "s5cmd";
      matches = [ "s5cmd" ];
      category = "AWS";
      description = "High-performance S3 and local filesystem execution tool; parallel transfers far faster than the AWS CLI for bulk operations.";
      link = "[github.com/peak/s5cmd](https://github.com/peak/s5cmd)";
    }
    {
      key = "session-manager-plugin";
      matches = [ "ssm-session-manager-plugin" ];
      category = "AWS";
      description = "AWS CLI plugin enabling `aws ssm start-session`: shell access to EC2 instances and port forwarding without SSH/bastion hosts.";
      link = "[docs.aws.amazon.com/systems-manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)";
    }

    # ── Kubernetes ─────────────────────────────────────────────────────────
    {
      key = "kubectl";
      matches = [ "kubectl" ];
      category = "Kubernetes";
      description = "Kubernetes CLI: homelab k3s cluster ops. Kubeconfig lives at `~/.kube/config` (contains client certs, never committed, not Nix-managed).";
      link = "[kubernetes.io/docs/reference/kubectl](https://kubernetes.io/docs/reference/kubectl/)";
    }
    {
      key = "helm (`kubernetes-helm`)";
      matches = [ "kubernetes-helm" ];
      category = "Kubernetes";
      description = "Kubernetes package manager: install and manage chart releases.";
      link = "[helm.sh](https://helm.sh)";
    }
    {
      key = "helmfile";
      matches = [ "helmfile" ];
      category = "Kubernetes";
      description = "Declarative spec for deploying multiple Helm releases together.";
      link = "[github.com/helmfile/helmfile](https://github.com/helmfile/helmfile)";
    }
    {
      key = "websocat";
      matches = [ "websocat" ];
      category = "Kubernetes";
      description = "Websocket client, for the parts of the Home Assistant API with no REST equivalent: entity/device registry edits, Lovelace resource management, and reading persistent notifications (no longer entities, so `/api/states` cannot see them).";
      link = "[github.com/vi/websocat](https://github.com/vi/websocat)";
    }

    # ── Secrets ────────────────────────────────────────────────────────────
    {
      key = "sops";
      matches = [ "sops" ];
      category = "Secrets";
      description = "Encrypts/decrypts secrets in files using age or PGP recipients, keeping ciphertext safe to commit.";
      link = "[github.com/getsops/sops](https://github.com/getsops/sops)";
    }
    {
      key = "age";
      matches = [ "age" ];
      category = "Secrets";
      description = "Simple, modern file encryption tool; the recipient/key mechanism sops uses here.";
      link = "[age-encryption.org](https://age-encryption.org)";
    }
    {
      key = "bitwarden-cli";
      matches = [ "bitwarden-cli" ];
      category = "Secrets";
      description = "Official Bitwarden CLI (`bw`); on macOS the prebuilt release binary. No agent: `export BW_SESSION=\"$(bw unlock --raw)\"` per shell.";
      link = "[bitwarden.com/help/cli](https://bitwarden.com/help/cli/)";
    }

    # ── Shell Multiplexing ─────────────────────────────────────────────────
    {
      key = "tmux";
      matches = [ "tmux" ];
      category = "Shell Multiplexing";
      description = "Terminal multiplexer: persistent sessions, split panes, detach/reattach. Vi key bindings configured. tmux-resurrect and tmux-continuum are also installed, so sessions survive a reboot: continuum wraps resurrect for automatic save and restore; neither works without the other.";
      link = "[github.com/tmux/tmux](https://github.com/tmux/tmux)";
    }
    {
      key = "tmux-sessionizer";
      matches = [ "tmux-sessionizer" ];
      category = "Shell Multiplexing";
      description = "An adaptation of ThePrimeagen's session-per-project flow (`prefix f`, or `<C-f>` in Neovim): fuzzy-pick a repo and create or switch to a tmux session named after it. Searches `\$TMUX_SESSIONIZER_DIRS` (colon-separated), defaulting to `~/repos`, this repo's own checkout plus its `config/` submodules, and every `atelier.configRepos` clone. The picker also offers `~ (home)` (the `main` session at `\$HOME`, also `prefix h`) and one entry per `atelier.tmux.sshSessions` host (a session running `ssh <host>`, which is also the session's default command, so new windows and splits connect too, over a multiplexed ssh connection); typing a name that matches nothing creates a scratch session of that name at `\$HOME`. Beyond the original it manages sessions too, in tmux's own flag vocabulary: a status column marks running sessions with `*` and the previous session with `-`, `ctrl-x` kills the highlighted entry's session (never the current one), and each open prunes detached sessions that continuum restored for a host or repo no longer in the config.";
      link = "[github.com/ThePrimeagen/tmux-sessionizer](https://github.com/ThePrimeagen/tmux-sessionizer)";
    }

    {
      key = "atelier-doctor";
      matches = [ "atelier-doctor" ];
      category = "Environment Management";
      description = "Reports drift between this machine and its config: a checkout that is missing, off the rev the config pins, or dirty, and links into the checkout (`~/.claude`, `~/.config/nvim`, the gitalias include) that no longer resolve. One line per problem, non-zero exit if any. Generated per config from the same options that set the links up.";
      link = "[ADR 0004](adr/0004-atelier-doctor-is-generated-from-the-config.md)";
    }

    # ── Firmware ───────────────────────────────────────────────────────────
    {
      key = "qmk";
      matches = [ "qmk" ];
      category = "Firmware";
      description = "QMK firmware CLI: compile and flash custom mechanical keyboard firmware (`qmk compile`, `qmk flash`). Dev profiles only.";
      link = "[qmk.fm](https://qmk.fm)";
    }

    # ── Environment Management ─────────────────────────────────────────────
    {
      key = "home-manager";
      matches = [ "home-manager" ];
      category = "Environment Management";
      description = "Manages the entire user environment declaratively via Nix. The tool that applies this config.";
      link = "[nix-community.github.io/home-manager](https://nix-community.github.io/home-manager/)";
    }
    {
      key = "just";
      matches = [ "just" ];
      category = "Environment Management";
      description = "Task runner / discoverability layer for this repo's own commands (`just --list` shows all of them).";
      link = "[github.com/casey/just](https://github.com/casey/just)";
    }
    {
      key = "nh";
      matches = [ "nh" ];
      category = "Environment Management";
      description = "Wraps darwin-rebuild/home-manager for `just switch`, printing a package/closure diff before activating.";
      link = "[github.com/nix-community/nh](https://github.com/nix-community/nh)";
    }
    {
      key = "direnv";
      matches = [ "direnv" ];
      category = "Environment Management";
      description = "Loads/unloads environment variables based on `.envrc` files when entering a directory. Integrates with Nix via `nix-direnv`.";
      link = "[direnv.net](https://direnv.net)";
    }

    # ── AI ─────────────────────────────────────────────────────────────────
    {
      key = "claude-code";
      matches = [ ];
      category = "AI";
      description = "Installed via its official native installer (curl-piped script), not npm or nixpkgs: ships multiple releases a week and self-updates in place, which nixpkgs packaging and Nix's rebuild cycle can't keep pace with.";
      link = "[claude.com/claude-code](https://claude.com/claude-code)";
    }

    # ── GUI (gui-linux / gui-darwin profiles only) ────────────────────────
    {
      key = "vscode";
      matches = [ "vscode" ];
      category = "GUI (gui-linux / gui-darwin profiles only)";
      description = "Code editor. Binary managed by Nix; extensions and settings via GitHub Settings Sync.";
      link = "[code.visualstudio.com](https://code.visualstudio.com)";
    }
    {
      key = "alacritty";
      matches = [ "alacritty" ];
      category = "GUI (gui-linux / gui-darwin profiles only)";
      description = "GPU-accelerated terminal emulator. Configured with FiraCode Nerd Font Mono and VS Code-style colors.";
      link = "[alacritty.org](https://alacritty.org)";
    }
    {
      key = "obsidian";
      matches = [ "obsidian" ];
      category = "GUI (gui-linux / gui-darwin profiles only)";
      description = "Markdown knowledge base. Notes repo is a separate clone.";
      link = "[obsidian.md](https://obsidian.md)";
    }
    {
      key = "bitwarden-desktop";
      matches = [ "bitwarden-desktop" ];
      category = "GUI (gui-linux / gui-darwin profiles only)";
      description = "Bitwarden desktop app, the GUI counterpart to the `bw` CLI. Installed on every Linux GUI config; darwin installs the `bitwarden` cask instead (macOS 12 or newer).";
      link = "[bitwarden.com/download](https://bitwarden.com/download/)";
    }
    {
      key = "google-chrome";
      matches = [
        "google-chrome"
        "chromium"
      ];
      category = "GUI (gui-linux / gui-darwin profiles only)";
      description = "Chrome (chromium on aarch64-linux, where Chrome has no nixpkgs build). Installed on every Linux GUI config and the default browser there; darwin installs the cask instead.";
      link = "[google.com/chrome](https://www.google.com/chrome/)";
    }
  ];

  # Documented but not visible via home.packages at all: no realized
  # package identity exists to match against, so the drift check can't
  # verify these automatically.
  nonPackageTools = [
    {
      key = "tailscale";
      category = "Networking";
      description = "Mesh VPN client. darwin installs the standalone `tailscale-app` Homebrew cask (menu-bar client); NixOS enables `services.tailscale`. Home-Manager-only Linux/WSL2 configs install nothing: the daemon needs root and a system service, so WSL2 uses the Windows client and other distros their own package. Joins your tailnet, so drop it on a machine that must not: `features.exclude = [ \"tailscale\" ]`.";
      link = "[tailscale.com](https://tailscale.com)";
    }
    {
      key = "gitalias";
      category = "Git";
      description = "Large collection of git aliases (e.g. `git la` for log, `git undo`). Managed as a git submodule fork, wired in via `programs.git.includes`: not a Nix package.";
      link = "[github.com/GitAlias/gitalias](https://github.com/GitAlias/gitalias)";
    }
  ];

  # Nix/home-manager plumbing that's expected to appear in every closure and
  # never needs a doc entry: implicitly injected by enabling programs (zsh
  # completion, bash, XDG mime defaults, HM's own manpage/session-var
  # generation), not something this repo's code chose to install.
  infraExclude = [
    "shared-mime-info"
    "dummy-xdg-mime-dirs1"
    "dummy-xdg-mime-dirs2"
    # NixOS only: fontconfig cache placeholders, from the interaction
    # between Home Manager's fonts.fontconfig module and NixOS's own system-
    # level one under useGlobalPkgs -- neither darwin nor standalone Home
    # Manager produces these.
    "dummy-fc-dir1"
    "dummy-fc-dir2"
    "hm-session-vars.fish"
    "hm-session-vars.sh"
    "home-configuration-reference-manpage"
    "man-db"
    "nix-zsh-completions"
  ];
}
