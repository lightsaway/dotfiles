# dotfiles

Choose one installation method per account. All commands below run from the checkout.
Keep it at a stable location. The installer uses `~/.dotfiles` directly or creates a
symlink to the checkout. It stops if that name belongs to another checkout.

## Portable installation

For macOS, Linux, BSD and other Unix hosts with Bash, Git, symlinks and standard
Unix utilities, start with the config-only path. It needs no administrator access.
Use Bash or Zsh for the interactive shell. Windows is outside the supported scope.

```sh
git clone https://github.com/lightsaway/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
bash scripts/link.sh --check
bash bootstrap.sh --portable
```

With Make, the last two commands are `make link-preview` and `make link`.
This links shell, Git, Vim, Neovim, Ammonite and terminal configs. It leaves package
installation to the host. Optional tools include Starship, fzf, Atuin, zoxide,
direnv, bat, eza, delta and Git LFS. Install Git LFS before working with LFS repos.
Run `make vim-plugins` and `make nvim-plugins` to install editor plugins. CoC needs Node.js.
Linux clipboard integration uses wl-clipboard on Wayland or xclip on X11.
On headless hosts tmux keeps its internal copy buffer.

Conflicting files and symlinks move into a unique private directory under
`${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/`. The installer checks parent directories first and restores
changed links on failure. `make rollback` previews the latest transaction.
Use `make rollback APPLY=1` to restore it. Rollback stops if a managed link
has been replaced. It leaves empty parent directories and recovery records.
A crash or forced kill may require manual recovery from the printed backup path.
`make brew-cleanup`, `wavDrop` and `oggDrop` preview by default. Use
`make brew-cleanup APPLY=1` or pass `--apply` to the audio functions.

Repeating the install
skips correct links. Keep machine-specific shell settings in `~/.extra` and Git
identity overrides in `~/.gitconfig-local`. Check `git var GIT_AUTHOR_IDENT` before
committing on a new account. Git global writes can follow the symlink into this repo.

## Managed installations

| Method | Hosts | Command |
| --- | --- | --- |
| Nix + Home Manager | Apple Silicon with Homebrew, Linux x86-64 or ARM64 | `make bootstrap` |
| Homebrew + portable links + Oh My Zsh | macOS | `make install` |

Run as your regular user. Bootstrap installs Nix through the Determinate installer
if missing. The macOS profile leaves daemon management to the installer. macOS
activation needs sudo and can change system defaults. Check the packages in
`nix/hosts/darwin.nix` first. Home Manager and portable links own overlapping
paths. Back up and move existing links out of the way before switching methods.
The Nix wrapper selects the architecture and passes the current username and
home directory with `--impure`. Pure evaluations use the original example accounts.

## Workstation commands

Open a new Bash or Zsh terminal or run `exec "$SHELL" -l`. Both interactive
shells complete `dot` commands. For scripts, use `~/.local/bin/dotfiles`.
Graphviz stays accessible through `command dot`.

| Command | Purpose |
| --- | --- |
| `dot status` | Show Git state, disk capacity and workstation checks |
| `dot doctor` | Check the current shell’s shortcuts, links, dependencies, identity and runtime selection |
| `dot versions` / `dot aliases` | Inspect active versions or shortcuts |
| `dot drift` | Compare portable links, explicitly installed Homebrew formulae and casks with the shared and local Brewfiles. Differences return a nonzero status. |
| `dot cache` | Measure shared caches in parallel and sort by disk usage |
| `dot cache --help` | List cleanup previews and the explicit apply option |
| `dot benchmark` / `dot check` | Benchmark startup or run the local regression suite |
| `dot outdated` / `dot update` | Check versions or run the Homebrew and Vim update target |
| `dot backup` / `dot restore` | Encrypt private settings or preview the latest recovery |
| `dot health` | Run checks, show a summary and save the full report. Use `--full` to display all details. Use `--quiet` for unattended runs. |
| `dot report` | Summarize the latest saved report. Add `--full` for details. |
| `dot history` | List saved runs with local timestamps, newest first. |
| `dot report 2` | Summarize the second newest report. Add `--full` for details. Use any number from the history. |
| `dot report --diff` | Compare the latest two reports, ignoring generation timestamps. |
| `dot schedule` | Preview a weekly health check on Mondays at 10 AM local time |

Reports include workstation checks, configuration drift, backup comparisons and
available updates. An issue returns exit status 1. The latest report remains at
`~/.local/state/dotfiles/health.log`. Each run saves a private copy in the
sibling `reports/` directory and removes dated reports older than 30 days.
Run `dot report --full | less` to page through long reports.

When a check fails or its findings change, a local notification suggests
running `dot report`. macOS uses `osascript`, and Linux uses `notify-send`
when available in a desktop session. Interactive terminals show a short
reminder while the latest report needs attention. Startup reads only a
local marker. A healthy run clears it. Available upgrades alone do not
trigger a notification.

The optional schedule needs a working user cron service. Install with
`dot schedule --apply`. Remove only its marked entry with
`dot schedule --remove --apply`. No upgrades, cache cleanup or uploads run
on this schedule. Review the report when a check signals drift.

### Private settings recovery

Install Python 3.9+ and age. Run `dot backup` after changing private settings.
It encrypts regular files named `~/.extra` and `~/.gitconfig-*` (simple names,
8 MiB combined limit), then decrypts and compares them before publishing a
timestamped snapshot in `~/.local/state/dotfiles/private/`. The backup excludes
SSH and cloud credentials stored elsewhere, projects and shell history.

**Keep a separate offline copy of `~/.config/dotfiles/backup.key` and a copy
of the encrypted snapshots off the workstation.** Losing the key makes the
snapshots unreadable. Anyone with both can read the private files. This setup
does not transfer either file off the machine.

On a fresh host, restore the key to the same path with mode 0600. Preview
`dot restore /path/to/snapshot.age`. Review file names and move conflicting
settings aside manually, then run `dot restore /path/to/snapshot.age --apply`.
Only missing files are restored. An existing changed file blocks the operation.
Omit the archive path to select the latest local snapshot.

## Ableton VST audit on macOS

From the checkout, run these offline checks with Python 3 and Apple's `lipo`
(Xcode Command Line Tools). They read metadata without loading plug-in code,
opening Live, installing updates or changing projects.

```sh
make vst-audit                        # Intel-only VST2/VST3 bundles
make vst-audit DETAILS=1              # Include paths and source links
make vst-projects                     # Count matching sets in ~/Projects
make vst-projects PROJECTS="/Volumes/Studio/Live Sets" DETAILS=1
```

The default scan covers the system and user Library/Audio/Plug-Ins/VST and
VST3 folders. Set `VST_ROOT` to replace them with a custom folder. For multiple
folders pass repeated `--root` or `--projects` options to
`python3 scripts/vst_audit.py`. Use `--database` to override Live 12's
`Live-plugins-1.db` path. The project scan relies on Live's internal database
schema. Refresh Live's plug-in scan after updating a bundle.

The scan counts each byte-distinct set once, skips Backup and Samples folders,
and matches VST2 IDs and VST3 UIDs to scanned paths. Counts include inactive
devices. Unmatched IDs may indicate missing plug-ins or a stale database.
A zero count only means no matching references were found in the scanned sets.
Audio Units, AAX and Max devices are outside this check.

Architecture comes from the installed binary. Migration suggestions in
`scripts/vst_support.tsv` are dated research keyed by filename. Verify the
vendor, format, license and operating system before upgrading. A native build
may require manual preset migration. Export stems and test on copies of sets
before disabling Rosetta or changing macOS.

## Machine-specific Homebrew packages

Keep shared packages in `.brewfile`. For packages unique to this checkout, create
`.brewfile.local` next to it. Git ignores this file. Copy it separately if you
want the same extras on another Mac.

```ruby
# One declaration per line, with double quotes
brew "ollama"
cask "miniconda"
```

Both files apply to installation, sync, drift checks and Bundle cleanup.
The local file accepts only simple `brew` and `cask` entries, blank lines and
whole-line comments. Remove the local entry when retiring a package so the
next sync won't reinstall it. Run `dot drift` to find undeclared installs.
Review `make brew-diff` separately before cleanup. It can also flag taps
and dependencies that weren't explicitly installed.

## Maintenance

- `make check` runs isolated shell and installer tests. Install Zsh to cover both shells.
- `make nix-check` evaluates the three locked profiles without building or activating.
- `make nix-update` refreshes the lock and evaluates profiles. Review and commit `flake.lock`.
- `make nix-switch` applies the selected profile for the current account.
- `make update` updates the Homebrew install and Vim plugins. Review `make brew-diff`
  before explicitly pruning with `make brew-cleanup APPLY=1`. Nix generations are removed only by `make nix-gc`.
- `make doctor` checks portable links, identity settings and active Go and Node paths offline.
- `make outdated` queries Go, Homebrew and mise where available. Go checks need curl and jq.
- `make go-update` updates only existing local Go archives linked from
  `~/.local/bin/{go,gofmt}` to `~/.local/opt/goX.Y.Z/bin/`. It checks the
  official archive digest and keeps the previous directory for recovery.
- `make help` lists all commands.

The package lists include mise for optional per-project version management.
Use `mise exec` in a project that needs a different runtime. Global shell
activation stays off so NVM, SDKMAN and local Go keep their precedence.
Use `btm` for process monitoring and `dust` for disk usage.
Existing npm caches and less histories stay in place. Fresh installations
use XDG cache and state directories for those files.

### Automated checks

- Run `make check` with Bats, jq, Bash, Zsh, Git, Vim and Neovim installed for
  full coverage. Bats tests use disposable directories, fake package managers
  and a synthetic Go archive.
- `make fmt` formats the shared Bash sources. `make lint` checks their formatting,
  runs ShellCheck at error severity and checks Zsh syntax.
- `make hooks` installs repository-local Lefthook checks. Commits run Gitleaks
  on staged changes, Git whitespace checks and lint for shell changes.
- `make check-startup` uses Python 3 to measure six warm starts after two warmups
  in an isolated home. Use `STARTUP_LIMIT_MS=500 make check-startup` to change
  the default 350 ms median limit on slower machines. Use `make bench-shell`
  to measure your full installed profile.
- GitHub Actions runs the portable suite on macOS and Ubuntu, scans the checkout
  for secrets and evaluates all three Nix profiles without activating them.

### Provisioning and update automation

- `bash scripts/check-provision.sh` tests installation and rollback using
  `git archive HEAD` in a temporary home. CI runs it on Ubuntu and macOS.
- Mutating link operations share an atomic `install.lock` directory under the
  dotfiles state directory. After a forced termination, confirm there is no
  running install or rollback and inspect the backup manifest before removing
  the empty lock with `rmdir`.
- Homebrew, SDKMAN, Rustup, Nix and vim-plug first-stage downloads are
  SHA-256 pinned in `scripts/verified-install.sh`. Verify a pin without
  executing it with `bash scripts/verified-install.sh nix --verify`. Review
  changes upstream before updating a hash. Later downloads are controlled
  by the respective installers.
- Dependabot checks GitHub Actions weekly. The Nix update workflow evaluates
  the refreshed lockfile on Mondays or on demand. Opening a PR is opt-in.
  It needs the repository variable `DOTFILES_UPDATE_PRS=true` and a scoped
  `DOTFILES_UPDATE_TOKEN` secret with contents and pull request write access.
  No automated merge or activation is configured.

### Cache cleanup

In a new Bash or Zsh session, use the `cache` function from any directory.

```sh
dot cache              # Show cache sizes
dot cache all          # Preview bulk cleanup
dot cache all --apply  # Run bulk cleanup (also dot cache --apply)
cache uv-prune         # Preview the command
cache uv-prune --apply # Remove unreachable uv entries
cache bun-prune        # Preview Bun's age-based cleanup
cache docker           # Check local engine usage and preview aged build-cache pruning
cache cargo            # Count downloaded crate archives
cache --help           # List targets
```

Bulk cleanup covers npm, Bun, both standard pnpm stores, Yarn Classic, Go
build and module caches, Cargo downloads, Playwright browsers, Zig, macOS
Xcode caches, uv pruning and local Docker build cache older than seven days.
Expect fresh downloads and rebuilds. Reinstall Playwright browsers before
running browser tests. Use separate targets for a full uv purge or dangling
Docker images. Missing tools are skipped. A failed target leaves other
targets running and the command returns a nonzero status at the end.

The equivalent Make commands run from the checkout.
The report includes Coursier, JetBrains and Bun temporary caches for inspection
only. Scanning large directories may take several minutes. Docker is queried
only when explicitly selected.

```sh
make cache-status
make cache-clean CACHE=all
make cache-clean CACHE=all APPLY=1
make cache-clean CACHE=uv-prune
make cache-clean CACHE=uv-prune APPLY=1
```

| CACHE | What APPLY=1 removes |
| --- | --- |
| `uv-prune` | Unreachable uv entries. Start here. |
| `uv` | The full active uv cache. Avoid this if environments symlink into the cache. |
| `yarn-mac` | Yarn Classic's older `~/Library/Caches/Yarn/v6` cache |
| `yarn` | Yarn Classic's `$XDG_CACHE_HOME/yarn/v6`, normally `~/.cache/yarn/v6` |
| `go` | Go build artifacts. Downloaded modules remain available. |
| `go-mod` | Shared Go module downloads under `~/go/pkg/mod` or `~/golang/pkg/mod` |
| `npm` | The shared npm package cache via npm |
| `bun-prune` | Bun packages older than 30 days on versions supporting `bun pm cache prune` |
| `bun` | The entire shared Bun package cache |
| `pnpm` | Unreferenced packages in the current pnpm version's shared store under `PNPM_HOME` |
| `cargo` | Downloaded `.crate` archives in `~/.cargo/registry/cache`. Keeps sources, index and Git checkouts. |
| `docker` | Unused local engine build cache with a seven-day age filter |
| `docker-images` | Dangling images created more than seven days ago |
| `playwright` | Shared Playwright browser and FFmpeg downloads. Reinstall browsers before testing. |
| `xcode` | Shared module, SDK statistics and symbol caches on macOS |
| `zig` | Shared compiler outputs and temporary files. Keeps downloaded packages. |

Only shared caches are in scope. Cleanup refuses redirected roots, including
project-local Go and uv overrides. Use the standard home cache directories
when invoking these commands. Python 3 powers the sorted report. No project sweep, `cargo clean`, project
DerivedData, `node_modules` or project `target` deletion is supported.
Cargo, Playwright, Xcode and Zig helpers require Python 3. Docker commands
require a local Unix socket and reject explicit host and builder overrides.
Docker previews show overall usage or all dangling images. The age filter
runs when pruning, so the displayed totals can overstate savings. Containers,
volumes and tagged images are excluded.

Stop affected builds and applications before cleanup. Full clears can require
downloads or rebuilds. Start with the prune targets where available.

### Tests

`make check` tests the portable installer, shell startup, cache cleanup and a
mock macOS preferences round trip. It also tests Vim and Neovim offline when installed. It runs ShellCheck at error severity if
available. The cache suite always checks the Make interface with a stub and
exercises installed uv, Yarn Classic and Go binaries in temporary directories.
Use `make nix-check` separately for the locked Nix profiles.

## Repository Structure

```
~/.dotfiles/
|
|-- flake.nix                    # Nix flake entry point
|-- bootstrap.sh                 # Nix or --portable
|-- scripts/                     # Config linking and isolated tests
|-- .brewfile                    # Homebrew packages (macOS)
|
|-- nix/
|   |-- home/
|   |   |-- common.nix          # Shared packages & program configs
|   |   |-- darwin.nix           # macOS-specific home-manager
|   |   |-- linux.nix            # Linux-specific home-manager
|   |-- hosts/
|   |   |-- darwin.nix           # nix-darwin system config + Homebrew casks
|   |-- overlays/
|       |-- default.nix          # Custom Nix package overlays
|
|-- shell/
|   |-- env.sh                   # Shared environment
|   |-- path.sh                  # PATH and package managers
|   |-- tools.sh                 # Runtime paths and lazy SDKMAN/NVM
|   |-- interactive.sh           # Shared aliases and functions
|   |-- bash/                    # Completion and history
|   |-- zsh/                     # Plugins, prompt and integrations
|   |-- aliases/
|   |   |-- common.sh            # Cross-platform aliases
|   |   |-- darwin.sh            # macOS-only aliases
|   |   |-- linux.sh             # Linux-only aliases
|   |-- functions/
|       |-- common.sh            # Cross-platform shell functions
|       |-- darwin.sh            # macOS-only functions (Finder, osascript)
|
|-- terminals/
|   |-- ghostty/config           # Ghostty terminal emulator config
|   |-- tmux/tmux.conf           # Tmux multiplexer config
|   |-- zellij/config.kdl        # Zellij multiplexer config
|
|-- git/config                   # Git configuration (aliases, colors, urls)
|-- nvim/                        # Neovim Lua modules and lazy-lock.json
|-- vim/vimrc                    # Vim configuration (vim-plug, plugins, theme)
|-- vscode/settings.json         # VSCode settings
|-- iterm2/                      # iTerm2 exported preferences
|-- mac/                         # macOS defaults & keyboard shortcuts
|-- predef.sc                    # Ammonite (Scala) REPL prelude
|-- cargo_packages               # Rust packages to install via cargo
|
|-- .zprofile                    # Zsh login environment
|-- .zshrc                       # Interactive Zsh
|-- .bashrc                      # Interactive Bash
|-- .bash_profile                # Bash config (entrypoint, sources .profile)
|-- .profile                     # Shared profile (entrypoint, sources shell/env.sh)
|
|-- legacy/
|   |-- install.sh               # Legacy setup script (Homebrew + symlinks)
|   |-- .aliases                 # Old aliases (replaced by shell/aliases/)
|   |-- .functions               # Old functions (replaced by shell/functions/)
|   |-- .env_default             # Old env vars (replaced by shell/env.sh)
|   |-- .gitconfig               # Old git config (replaced by git/config)
|   |-- .vimrc                   # Old vim config (replaced by vim/vimrc)
```

The root shell files serve the portable and Homebrew paths. Home Manager generates
its own Zsh configuration and loads the shared environment and interactive commands. Only `legacy/install.sh`
is active in the legacy directory.

## What's Included

### Packages

Managed declaratively through Nix (`nix/home/common.nix`) or Homebrew (`.brewfile`).

| Category | Tools |
|---|---|
| **Core utils** | coreutils, findutils, gnu-tar, gnu-sed, moreutils, grep |
| **Search** | ripgrep, fzf, fd, tree, zoxide |
| **Git** | git, git-crypt, git-lfs, git-extras, tig, gh, lazygit, delta |
| **Shell** | zsh + oh-my-zsh, bash, thefuck, direnv, atuin (history) |
| **Modern CLI** | eza (ls), bat (cat), dust (du), duf (df), btop (top), tldr, curlie |
| **Languages** | go, python3/uv, rust/rustup, zig, bun, scala/sbt/maven/ammonite, jenv, nvm |
| **Cloud/Infra** | awscli, terraform (tfenv), helm, kustomize, kubectl |
| **Data** | jq, yq, postgresql, mysql-client, librdkafka |
| **Media** | ffmpeg, flac, imagemagick |
| **Network** | wget, gnupg, nmap, socat, mkcert, openssh |
| **AI** | aichat |

### Terminal Emulators

Both are included as macOS casks. Choose whichever you prefer:

| Terminal | Config Location | Highlights |
|---|---|---|
| **Ghostty** | `terminals/ghostty/config` | GPU-accelerated, native macOS tabs, built-in splits, global quick-terminal shortcut disabled |
| **iTerm2** | `iterm2/com.googlecode.iterm2.plist` | Mature, feature-rich, extensive customization |

### Terminal Multiplexers

Both are installed and configured. Use either depending on your preference:

| Multiplexer | Config Location | Style | Best For |
|---|---|---|---|
| **Tmux** | `terminals/tmux/tmux.conf` | Prefix-based (`Ctrl-a`) | Remote servers, established workflows, plugin ecosystem |
| **Zellij** | `terminals/zellij/config.kdl` | Direct keys (`Alt+key`) | Modern UX, session persistence, no prefix needed |

#### Tmux Keybindings

All keybindings use the `Ctrl-a` prefix (instead of the default `Ctrl-b`).

| Action | Keys |
|---|---|
| Split horizontal | `Ctrl-a` then `\|` |
| Split vertical | `Ctrl-a` then `-` |
| Navigate panes | `Ctrl-a` then `h/j/k/l` |
| Resize panes | `Ctrl-a` then `H/J/K/L` |
| Next/prev window | `Shift+Right` / `Shift+Left` |
| New window | `Ctrl-a` then `c` |
| Reload config | `Ctrl-a` then `r` |
| Copy mode (vim) | `Ctrl-a` then `[`, select with `v`, yank with `y` |

#### Zellij Keybindings

No prefix needed - all keys use `Alt` modifier directly.

| Action | Keys |
|---|---|
| Split right | `Alt+\|` |
| Split down | `Alt+-` |
| Navigate panes | `Alt+h/j/k/l` |
| Resize panes | `Alt+H/J/K/L` |
| New tab | `Alt+t` |
| Switch tabs | `Alt+1-5` or `Alt+[/]` |
| Close pane | `Alt+w` |
| Fullscreen | `Alt+f` |
| Floating pane | `Alt+F` |
| Scroll mode | `Alt+s` (then `j/k/d/u` to scroll) |
| Detach | `Alt+d` |

### Shell

**Zsh** with oh-my-zsh is the primary shell. Prompt is powered by [Starship](https://starship.rs/).

#### Starship Prompt

Config: `terminals/starship.toml`

The prompt shows contextual info only when relevant:

```
~/projects/myapp  main !2+1 ?3  18.x  3.12  5s
❯
                                                                    14:30
```

- **Directory** — truncated to repo root, with icons for known folders
- **Git** — branch, dirty state (`!` modified, `+` staged, `?` untracked), ahead/behind
- **Languages** — version shown only when detected (Scala, Java, Node, TypeScript, Python, Go, Rust, Zig)
- **Infra** — Docker context, Kubernetes cluster/namespace, Terraform workspace, Nix shell, AWS profile
- **Duration** — command execution time (shown if >3s)
- **Time** — clock in right prompt
- **Prompt char** — `❯` (magenta on success, red on failure, `❮` green in vim mode)

#### Shell Configuration

Login shells read `.bash_profile` or `.zprofile`. Both load `.profile`, which
initializes the shared environment and reads `~/.extra` once. Keep that file
quiet and safe for non-interactive login commands. Interactive shells also
read `.bashrc` or `.zshrc`, including when started without a login profile.
Zsh initializes completion through Oh My Zsh or native compinit before
loading personal aliases. Homebrew Bash 4.2+ supports bash-completion v2.

Node is available immediately when NVM has an active version or a fully
pinned default. The first `nvm` command loads the manager. Dynamic defaults
such as `lts/*` use normal NVM initialization when no version is active.
Avoid sourcing NVM again from `~/.extra`.

SDKMAN candidate paths are available immediately. The first interactive
`sdk` command loads the manager, including its completion and auto-env hooks.
The separate `cleanup` command previews recursive `.DS_Store` removal in the
current directory. Run `cleanup --apply` to confirm.
After editing startup files, open a new terminal or run `exec "$SHELL" -l`.
Use `make bench-shell` with Hyperfine to time installed interactive shells.

- `shell/interactive.sh` loads shared and OS-specific commands once.
- `shell/aliases/common.sh` - Navigation (`..`, `...`), modern ls via eza, colored grep, git/kubectl shortcuts, audio processing.
- `shell/aliases/darwin.sh` - macOS-specific: `flush` (DNS), `show`/`hide` (Finder), `afk` (lock screen), `emptytrash`, Chrome/Sublime/VSCode launchers.
- `shell/aliases/linux.sh` - Linux equivalents: `open` (xdg-open), `pbcopy`/`pbpaste` (xclip), `flush` (systemd-resolve), `afk` (loginctl).
- `shell/functions/common.sh` - `mkd`, `targz`, `fs`, `server` (python3 HTTP), `json`, `gz`, `digga`, `getcertnames`, `tre`, Kafka helpers.
- `shell/functions/darwin.sh` - `cdf` (cd to Finder window), `s` (open in Sublime), `o` (open in Finder).

**Oh-my-zsh plugins**: git, kubectl, docker, dotenv, docker-compose, tmux.

Run `dot doctor` inside an interactive Bash or Zsh session after changing
plugins or updating the checkout. The shell function checks the active aliases
and functions against `shell/shortcuts.sh`. A missing shortcut, alias/function
collision or changed binding for a protected shortcut such as `gl` or `j`
returns a nonzero status. Missing optional tools produce warnings. The check
doesn't execute the shortcuts. Standalone `dotfiles doctor`, `make doctor`
and scheduled health checks cannot see the calling shell's aliases.

When adding or retiring a shortcut, update the manifest and add a behavior test
where appropriate. `make check` exercises both shells in disposable homes,
including optional tools, plugin conflicts and the Autojump fallback. With
zoxide 0.10 installed it also tests a real history merge in a temporary database.

In Bash and Zsh, `j pgmq` and `z pgmq` use the same zoxide history.
Use `zi pgmq` to pick among matches with fzf. Visit a directory once with
`cd` to teach zoxide its path. When migrating from Autojump with zoxide 0.10,
run `zoxide import autojump --merge` once to keep existing history.

**Additional integrations**: thefuck (command correction), atuin (searchable shell history), zoxide (smart cd), direnv (per-directory env), fzf (fuzzy finder).

### Git

Both installation methods load `git/config`.

- **Delta** as the pager (side-by-side diffs with syntax highlighting)
- **Aliases** include `git l` (log graph), `git s` (short status), `git d` (tracked changes since HEAD), `git go <branch>` (checkout or create), `git ca` (add all + commit), `git dm` (preview merged branches), `git pushall` (push to all remotes)
- Branches created from local branches start without an upstream. The first plain `git push` sets one. Existing upstreams stay unchanged.
- Branches sort by most recent commit and tags by descending version. Status shows the stash count. Submodule diffs show commits.
- **URL shorthands** - `gh:user/repo` expands to `git@github.com:user/repo`
- **Auto-correct** enabled for typos
- **LFS** enabled
- **Local overrides** in `~/.gitconfig-local` include machine-specific tools such as SourceTree.

### Neovim

Vim remains the default. Start Neovim with `nvim .` or `nvim path/to/file`.
Use Neovim 0.11.3 or later for the plugin setup. After linking the configs,
run `make nvim-plugins` to install lazy.nvim and the versions in
`nvim/lazy-lock.json`. Opening a file on a new machine works without this step.
Review lockfile changes after updating plugins through `:Lazy`.

- `nvim/lua/dotfiles/editor.lua` sets recovery, indentation, navigation and
  Tree-sitter highlighting for installed parsers.
- `plugins.lua` configures Catppuccin Mocha, Snacks, which-key, Gitsigns,
  Fugitive, Conform and nvim-lspconfig.
- `lsp.lua` enables installed servers found on PATH. These include gopls,
  rust-analyzer, clangd, Pyright, typescript-language-server, Metals, lua-language-server,
  ZLS and nil. Install servers per host or project. Check attached clients with
  `:checkhealth vim.lsp` and formatters with `:ConformInfo`.

Press `,` and pause to see shortcuts. Use `,f` for files, `,r` for project
search, `,n` for the explorer, `,gg` for Git, and `,F` to format on demand.
With a language server attached, `gd` jumps to a definition, `K` shows
documentation, `,rn` renames and `Ctrl+Space` requests completion.
Use `Ctrl+n` and `Ctrl+p` to select a completion, then `Ctrl+y` to accept.

#### Go development in Neovim

Open a Go file inside a module. Go shortcuts use the comma leader and are
local to Go buffers. Tests use the native Go runner with caching disabled.
Formatting runs on demand and applies goimports followed by gofumpt when
available, with gofmt as a fallback.

| Shortcut | Action |
| --- | --- |
| `,F` | Organize imports and format |
| `,tn` / `,tf` | Run the nearest test or the file's tests |
| `,ts` / `,to` | Toggle the test summary or inspect output |
| `,db` / `,dt` | Toggle a breakpoint or debug the nearest test |
| `,dc` / `,dx` | Start or continue debugging, or stop |
| `F10` / `F11` | Step over or into |
| `,gl` | Run golangci-lint from the nearest go.mod |
| `,gv` | Run govulncheck from the nearest go.mod |

Both module checks open a terminal split. Use `:close` to dismiss it.
The vulnerability check normally needs access to the public Go vulnerability
database. Neither check runs on save.

For a new host, put Go, gopls, goimports, gofumpt, dlv, golangci-lint and
govulncheck on PATH. The Nix profile provides the tools. On a Homebrew setup,
install goimports with `go install golang.org/x/tools/cmd/goimports@latest`
if needed. Run `make nvim-plugins` with a C compiler available to build the
pinned Go Tree-sitter parser. Use `:Lazy build tree-sitter-go` to rebuild it.
Restart the shell if the Go bin directory was just created.

For a manual Go installation, link both `go` and `gofmt` into
`~/.local/bin`. Bash and Zsh prefer these binaries over Homebrew.
Check the active installation with `go version` and `go env GOROOT`.
Homebrew upgrades leave the manual installation unchanged.

Run `make check-go` to test the linked Neovim profile on a temporary Go module.
This opt-in check launches Delve, exercises a breakpoint and runs the linter.
It checks for the vulnerability scanner without contacting its database.

### Vim

Configured with [vim-plug](https://github.com/junegunn/vim-plug). Theme: **Catppuccin Mocha**. Leader key: `,`.

The base config works without plugins. Run `make vim-plugins` to install vim-plug
and apply the plugin commits pinned in `vim/vimrc`. Change a pin explicitly to upgrade.
The Homebrew installer installs missing plugins. CoC manages
its own extensions. Vim stores swap and temporary write backups under
`~/.vim/` and keeps undo history in `~/.vim/undodir/`. Go formatting prefers
`goimports` and falls back to `gofmt`.

**Plugins:**

| Plugin | Purpose |
|---|---|
| **fzf.vim** | Fuzzy finder for files, buffers, grep, git |
| **NERDTree** | File explorer sidebar |
| **vim-fugitive** | Git integration (`:Git`, `:Gdiffsplit`, `:Git blame`) |
| **vim-gitgutter** | Show git diff in sign column |
| **vim-surround** | Change surrounding quotes/brackets (`cs"'`, `ysiw)`) |
| **vim-commentary** | Toggle comments (`gcc` line, `gc` selection) |
| **vim-visual-multi** | Multiple cursors (`Ctrl-n`) |
| **auto-pairs** | Auto-close brackets and quotes |
| **lightline** | Status line with git branch |
| **coc.nvim** | LSP client - autocomplete, go-to-def, diagnostics, hover, rename |
| **vim-go** | Go development (goimports, highlights) |
| **rust.vim** | Rust development (auto rustfmt on save) |
| **vim-scala** | Scala syntax |
| **yats.vim** | TypeScript/TSX syntax and highlighting |
| **zig.vim** | Zig syntax |

**Keybindings (Leader = `,`):**

| Keys | Action |
|---|---|
| `,f` | Find files (FZF) |
| `,r` | Ripgrep search across files |
| `,b` | Switch buffer |
| `,/` | Search current buffer lines |
| `,h` | File history |
| `,K` | Grep word under cursor |
| `,n` | Toggle NERDTree |
| `,j` | Reveal current file in NERDTree |
| `,w` | Save file |
| `,q` | Close buffer |
| `,<space>` | Clear search highlight |
| `Ctrl+h/j/k/l` | Navigate splits |
| `Shift+h/l` | Previous/next buffer |
| `jj` | Escape (insert mode) |
| `Space` | Enter command mode |
| `,gg` | Git status |
| `,gd` | Git diff split |
| `,gl` | Git log |
| `,gb` | Git blame |
| `,ga` | Stage hunk |
| `,gu` | Undo hunk |
| `,gp` | Preview hunk |
| `]g` / `[g` | Next/previous git hunk |
| **LSP (CoC)** | |
| `gd` | Go to definition |
| `gy` | Go to type definition |
| `gi` | Go to implementation |
| `gr` | Find references |
| `K` | Hover documentation |
| `,rn` | Rename symbol |
| `,ca` | Code actions |
| `,cf` | Quick fix |
| `,F` | Format file/selection |
| `[d` / `]d` | Previous/next diagnostic |
| `,d` | List all diagnostics |
| `,o` | Outline (symbols in file) |
| `,s` | Search workspace symbols |
| `Tab` / `Shift+Tab` | Navigate completion menu |
| `Enter` | Confirm completion |
| `Ctrl+Space` | Trigger completion manually |

**LSP languages (auto-installed via CoC extensions):**
- **TypeScript/JavaScript** — `coc-tsserver` (auto-imports, refactoring, diagnostics)
- **Scala** — `coc-metals` (Metals LSP, worksheet support, implicit hints)
- **Go** — `coc-go` (gopls)
- **Rust** — `coc-rust-analyzer` (clippy on save)
- **Python** — `coc-pyright`
- **JSON/HTML/CSS** — schema validation, completions

**Features:**
- Relative line numbers, persistent undo, system clipboard integration
- ripgrep as grep backend, smart case search
- Trim trailing whitespace in source files while preserving Markdown line breaks
- 4-space indent default, 2-space for JS/TS/JSON/YAML/HTML/CSS/Nix
- Auto-close NERDTree when it's the last window
- Cursor shape changes per mode (block/line/underline)

---

## Nix Architecture

```
flake.nix
  |
  |-- darwinConfigurations."atoshi-mac"     (macOS)
  |     |-- nix/hosts/darwin.nix            System config, macOS defaults, Homebrew casks
  |     |-- nix/home/common.nix             Shared packages & programs
  |     |-- nix/home/darwin.nix             macOS-specific home config
  |
  |-- homeConfigurations."atoshi-linux"     (Linux x86_64)
  |     |-- nix/home/common.nix             Shared packages & programs
  |     |-- nix/home/linux.nix              Linux-specific (xclip, xdg-utils)
  |
  |-- homeConfigurations."atoshi-linux-arm" (Linux aarch64)
        |-- nix/home/common.nix
        |-- nix/home/linux.nix
```

### How Nix and Homebrew Coexist

- **Nix** manages all cross-platform CLI tools. These work identically on macOS and Linux.
- **Homebrew** (via nix-darwin) manages macOS GUI apps (casks), JVM tooling (sbt/scala/maven), version managers (pyenv/jenv/nvm/tfenv), and a few macOS-specific formulae.
- Activation installs declared Homebrew dependencies. Automatic upgrades and pruning are disabled.

### Adding a New Package

#### Step 1: Find the package name

Nix package names don't always match brew names. Search for the right name:

```bash
# Search by name
nix search nixpkgs redis
nix search nixpkgs nodejs

# Or browse https://search.nixos.org/packages
```

The output shows the attribute name (e.g., `legacyPackages.x86_64-linux.redis`) — the part after the last dot is what you use (`redis`).

#### Step 2: Decide where it goes

| What | Where to add | File |
|---|---|---|
| CLI tool (cross-platform) | `home.packages` | `nix/home/common.nix` |
| CLI tool (macOS only) | `home.packages` | `nix/home/darwin.nix` |
| CLI tool (Linux only) | `home.packages` | `nix/home/linux.nix` |
| macOS brew formula | `homebrew.brews` | `nix/hosts/darwin.nix` |
| macOS GUI app (cask) | `homebrew.casks` | `nix/hosts/darwin.nix` |
| Tool with its own config | `programs.<name>` | `nix/home/common.nix` |

#### Step 3: Add it

**Cross-platform CLI tool** — add to the `home.packages` list:

```nix
# nix/home/common.nix
home.packages = with pkgs; [
  # ... existing packages ...
  redis       # <-- just add the package name
  mongosh
];
```

**Tool with home-manager integration** — some tools have dedicated config modules (check [home-manager options](https://nix-community.github.io/home-manager/options.xhtml)):

```nix
# nix/home/common.nix
programs.tmux = {
  enable = true;       # Installs the package AND manages its config
  extraConfig = "...";
};
```

Common `programs.*` modules: git, zsh, fzf, bat, eza, direnv, atuin, zoxide, starship, tmux, vim, gh, htop, btop. These are preferred over raw `home.packages` because they integrate config management.

**macOS brew formula** (things that don't work well in Nix — GUI apps, JVM version managers, etc.):

```nix
# nix/hosts/darwin.nix
homebrew.brews = [
  # ... existing ...
  "your-formula"
];
```

**macOS GUI app (cask):**

```nix
# nix/hosts/darwin.nix
homebrew.casks = [
  # ... existing ...
  "your-app"
];
```

#### Step 4: Apply

```bash
cd ~/.dotfiles

make nix-switch
```

If the build fails, Nix tells you exactly what's wrong — usually a typo in the package name. Nothing changes on your system until the build fully succeeds.

#### Step 5: Commit

```bash
git add -A && git commit -m "add <package-name>"
```

### Quick Reference: Common Operations

```bash
# Try a package without installing permanently
nix shell nixpkgs#k6
nix shell nixpkgs#aircrack-ng

# Try multiple packages at once
nix shell nixpkgs#k6 nixpkgs#hey nixpkgs#wrk

# Run a command from a package without even entering a shell
nix run nixpkgs#cowsay -- "hello"

# See what would change before applying
make nix-check

# Rollback if something breaks
sudo darwin-rebuild switch --rollback           # macOS
home-manager generations                   # list previous states (Linux)

# Update all Nix packages to latest versions
cd ~/.dotfiles
nix flake update                           # updates flake.lock
make nix-switch

# Garbage collect old generations (free disk space)
nix-collect-garbage -d
```

### Project-Specific Environments

Instead of installing dev tools globally, use per-project Nix shells. Create a `flake.nix` in any project:

```nix
# myproject/flake.nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { nixpkgs, ... }:
    let pkgs = nixpkgs.legacyPackages.aarch64-darwin;
    in {
      devShells.aarch64-darwin.default = pkgs.mkShell {
        packages = with pkgs; [ nodejs_22 pnpm typescript ];
      };
    };
}
```

Then: `cd myproject && nix develop` — you get those tools, scoped to that project. When using `direnv` (already configured), add a `.envrc` with `use flake` and it loads automatically when you `cd` into the project.

### Rollback

Both nix-darwin and home-manager keep generations. If something breaks:

```bash
# List previous generations
darwin-rebuild --list-generations   # macOS
home-manager generations            # Linux

# Switch back to a previous generation
sudo darwin-rebuild switch --rollback
```

---

## macOS System Defaults

Managed declaratively in `nix/hosts/darwin.nix` under `system.defaults`:

- Finder: show all extensions, show POSIX path in title bar
- Dock: auto-hide, no recent apps, 48px tile size
- Trackpad: tap to click, three-finger drag
- Global: no auto-capitalize, no auto-correct

### Performance

`make mac-status` displays disk space, power modes and animation preferences.
`make mac-performance` saves the original values once and reduces Dock, Finder and
window animations. `make mac-restore` restores those values, including absent keys.
Sign out and back in to refresh running apps. Some macOS releases ignore individual
animation settings. These settings change perceived latency only.

On [supported Macs](https://support.apple.com/en-us/101613), select High Power
for the power adapter in System Settings under Battery or Energy. Leave battery
on Automatic. High Power can increase fan noise under sustained workloads.
Restore Automatic on the adapter to undo it. The scripts never change power modes,
sleep, hibernation, disk verification or security controls.

---

## Customization

### Fork and Personalize

1. Fork this repo
2. Set your Git identity with `git config --file ~/.gitconfig-local user.name "Your Name"` and `git config --file ~/.gitconfig-local user.email "you@example.com"`.
3. Customize the package list in `nix/home/common.nix` or `.brewfile`.
4. Customize macOS apps and defaults in `nix/hosts/darwin.nix`.

### Adding OS-Specific Aliases

Add to the appropriate file in `shell/aliases/`:
- Both platforms: `shell/aliases/common.sh`
- macOS only: `shell/aliases/darwin.sh`
- Linux only: `shell/aliases/linux.sh`

The OS detection in `shell/interactive.sh` automatically sources the right files.

### Switching Default Terminal/Multiplexer

All terminal and multiplexer configs are independent. Just open whichever you prefer:

```bash
# Terminal emulators (macOS)
open -a Ghostty
open -a iTerm

# Multiplexers
tmux                    # Start tmux
tmux attach             # Reattach to existing session
zellij                  # Start zellij
zellij attach           # Reattach to existing session
```

---

## Useful Aliases & Commands

The shell aliases and functions are loaded in interactive Bash and Zsh sessions.
Use `alias` to list shortcuts and `type name` to see how the shell resolves one.
Use `command du`, `command ps` or `command cat` when you need the original command.

| Helper | Purpose |
|---|---|
| `incognito` | Start a temporary shell without user startup hooks or persistent shell history. Use `exit` to return. Terminal logs and external programs can still record activity. |
| `publicip` | Query the public IP via OpenDNS using dig. Linux retains its system ip command. |
| `cpwd` | Copy the current directory on macOS, Wayland or X11 |
| `fs` | Show file sizes including hidden entries |
| `json` | Pretty-print JSON from a string, file or stdin with Python 3 |
| `gdiff a b` | Show Git word differences between two files |
| `kfk_send` / `kfk_read` | Kafka console tools, if installed. Pass a topic and optional bootstrap server. |

### Navigation
| Alias | Command |
|---|---|
| `..` / `...` / `....` | Navigate up directories |
| `p` | `cd ~/projects` |
| `dl` | `cd ~/Downloads` |

### Git
| Alias | Command |
|---|---|
| `g` | `git` |
| `git l` | Pretty log graph (last 20 commits) |
| `git s` | Short status |
| `git d` | Show staged and unstaged changes together against HEAD, with a diff stat |
| `git contributors` | List contributors to HEAD, including when run from a script |
| `git retag TAG` | Preview replacement of a lightweight tag. Adding `--apply` deletes the matching tag on origin and moves the local tag to HEAD. Publishing the replacement requires a separate push. |
| `git go <branch>` | Checkout or create branch |
| `git ca` | Add all + commit |
| `git dm` / `git cleanup` | Preview branches merged into HEAD / the default branch. Add `--apply` to delete eligible branches with `git branch -d`. |
| `git cm` | Switch to the default branch using origin/HEAD, main or master |
| `git pick` / `git uncommit` | Cherry-pick / undo the last commit while keeping changes staged. Avoids git-extras conflicts with `git cp` and `git undo`. |
| `git mpr 42 [branch]` | Fetch a pull request and merge it into the current or an existing local branch with a merge commit |
| `git p` | Pull with recursive submodule handling |
| `git fc "two words"` / `git fm "two words"` | Search changes / commit messages |

### Kubernetes
| Alias | Command |
|---|---|
| `k` | `kubectl` |
| `pods` | `kubectl get pods` |

### Files & Search
| Alias/Tool | What it does |
|---|---|
| `l` / `la` / `ls` | List files via eza (colorized, icons) |
| `rg <pattern>` | Search file contents (ripgrep) |
| `fd <name>` | Find files by name |
| `fzf` | Fuzzy find anything |
| `bat <file>` | Cat with syntax highlighting |
| `dust` | Disk usage (visual) |
| `duf` | Disk free (visual) |
| `tldr <command>` | Quick command examples |
| `lazygit` | Git TUI |

### macOS Only
| Alias | Command |
|---|---|
| `flush` | Flush DNS cache |
| `show` / `hide` | Show/hide hidden files in Finder |
| `afk` | Send the macOS lock shortcut via System Events. Requires Accessibility permission. |
| `update` | Run `make update` in the dotfiles checkout |
| `emptytrash` | Empty Finder Trash |
| `chromekill` | Kill Chrome renderer processes |
| `stfu` / `pumpitup` | Mute / max volume |

### Audio Processing
| Alias | Command |
|---|---|
| `wav2mp3` | Convert all WAV to MP3 in current directory |
| `wav2ogg` | Convert all WAV to OGG in current directory |
| `wavDrop` / `oggDrop` | Preview matching files recursively. Pass `--apply` to delete. |
