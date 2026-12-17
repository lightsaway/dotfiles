.PHONY: help install bootstrap update brew-sync brew-cleanup brew-outdated brew-diff vim-plugins link link-preview clean omz-update check nix-check nix-switch nix-switch-linux nix-update nix-gc

DOTFILES := $(CURDIR)
BREWFILE := $(DOTFILES)/.brewfile

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

# =============================================================================
# Setup
# =============================================================================

install: ## Run legacy installer (Homebrew path)
	@bash legacy/install.sh

bootstrap: ## Run Nix bootstrap (recommended for new machines)
	@bash bootstrap.sh

# =============================================================================
# Homebrew
# =============================================================================

brew-sync: ## Install/upgrade packages from .brewfile
	brew update
	brew upgrade
	brew bundle --file="$(BREWFILE)"

brew-cleanup brew-diff clean: export HOMEBREW_NO_AUTOREMOVE := 1
brew-cleanup: ## Preview unmanaged packages and caches. Add APPLY=1 to prune
ifeq ($(origin APPLY):$(APPLY),command line:1)
	brew bundle cleanup --file="$(BREWFILE)" --force
	brew cleanup --prune=all
else
	brew bundle cleanup --file="$(BREWFILE)"
	brew cleanup --dry-run
endif

brew-outdated: ## Show outdated packages
	@brew outdated

brew-diff: ## Preview cleanup against shared and local packages
	@brew bundle cleanup --file="$(BREWFILE)"

# =============================================================================
# Nix
# =============================================================================

nix-switch: ## Activate the Nix profile for this OS, CPU and account
	@bash bootstrap.sh --switch

nix-switch-linux: nix-switch ## Compatibility alias for nix-switch

nix-check: ## Evaluate all pinned profiles without activating
	nix flake check --no-build --all-systems --no-update-lock-file

nix-update: ## Update Nix flake inputs and evaluate profiles
	nix flake update
	$(MAKE) nix-check

nix-gc: ## Garbage collect old Nix generations
	nix-collect-garbage -d

# =============================================================================
# Maintenance
# =============================================================================

update: brew-sync vim-plugins ## Update Homebrew and Vim without pruning packages

vim-plugins: ## Install/update Vim plugins
	@bash scripts/vim-plugins.sh update

.PHONY: nvim-plugins
nvim-plugins: ## Install Neovim plugins
	@bash scripts/nvim-plugins.sh

.PHONY: rollback
rollback: ## Preview the most recent link transaction. Add APPLY=1 to undo it
ifeq ($(origin APPLY):$(APPLY),command line:1)
	@bash scripts/link.sh --rollback
else
	@bash scripts/link.sh --rollback-preview
endif

link-preview: ## List config changes without writing anything
	@bash scripts/link.sh --check

link: ## Install portable configs and back up conflicts
	@bash scripts/link.sh

.PHONY: bench-shell
bench-shell: ## Benchmark installed Bash and Zsh startup with Hyperfine
	@hyperfine --warmup 3 --runs 10 'bash -ic exit' 'zsh -ic exit'

check: ## Run isolated portable install and shell checks
	@LC_ALL=C bash scripts/check.sh
	@if command -v bats >/dev/null; then LC_ALL=C bats tests; else echo "Install bats-core for safety tests"; fi
	@LC_ALL=C bash scripts/check-aliases.sh
	@LC_ALL=C bash scripts/check-cache.sh
	@LC_ALL=C bash scripts/check-mac.sh
	@LC_ALL=C bash scripts/check-vim.sh
	@LC_ALL=C bash scripts/check-nvim.sh
	@if command -v shellcheck >/dev/null; then shellcheck -s bash -S error .bashrc .bash_profile .profile git/branches.sh shell/*.sh shell/*/*.sh scripts/*.sh bootstrap.sh legacy/install.sh mac/*.sh mac/.settings.osx; fi

omz-update: ## Update oh-my-zsh and plugins
	git -C oh-my-zsh pull --ff-only
	git -C oh-my-zsh/custom/plugins/zsh-autosuggestions pull --ff-only
	git -C oh-my-zsh/custom/plugins/zsh-syntax-highlighting pull --ff-only
	@echo "Oh-my-zsh updated"

clean: ## Clean Homebrew caches (use nix-gc separately for generations)
	brew cleanup

.PHONY: mac-status mac-performance mac-restore
mac-status: ## Show power modes, disk space and animation settings
	@bash mac/performance.sh status

mac-performance: ## Save and reduce macOS animations
	@bash mac/performance.sh apply

mac-restore: ## Restore saved macOS animation preferences
	@bash mac/performance.sh restore

.PHONY: cache-status cache-clean
cache-status: ## Measure development caches (may take several minutes)
	@bash scripts/cache.sh status

cache_action := preview
ifeq ($(origin APPLY),command line)
ifeq ($(APPLY),1)
cache_action := apply
endif
endif

cache-clean: ## Preview shared CACHE=target. Add APPLY=1 to execute
	@bash scripts/cache.sh $(cache_action) "$$CACHE"

.PHONY: check-go
check-go: ## Verify the installed Neovim Go stack with a temporary module and debugger
	@LC_ALL=C bash scripts/check-go.sh

.PHONY: doctor outdated go-update
doctor: ## Check active tools, portable links, Git identity and runtime conflicts
	@bash scripts/doctor.sh

outdated: ## Check Go releases and installed package managers
	@if command -v go >/dev/null; then bash scripts/go-update.sh check; fi
	@if command -v brew >/dev/null; then HOMEBREW_NO_AUTO_UPDATE=1 brew outdated; fi
	@if command -v mise >/dev/null; then mise outdated; fi

go-update: ## Update the local Go archive after checking its SHA-256 digest
	@bash scripts/go-update.sh update

.PHONY: lint fmt hooks check-startup
shell_files := .bashrc .bash_profile .profile git/branches.sh shell/*.sh shell/*/*.sh scripts/*.sh bootstrap.sh legacy/install.sh mac/*.sh mac/.settings.osx
lint: ## Check shell syntax, ShellCheck errors and formatting
	@shellcheck -s bash -S error $(shell_files)
	@shfmt -ln bash -i 2 -ci -d $(shell_files)
	@for file in .zprofile .zshrc shell/zsh/*.zsh; do zsh -n "$$file" || exit 1; done

fmt: ## Format Bash and shared shell files
	@shfmt -ln bash -i 2 -ci -w $(shell_files)

hooks: ## Install the repository's local Lefthook pre-commit checks
	@lefthook install

check-startup: ## Check isolated Bash and Zsh startup times
	@python3 scripts/check-startup.py

.PHONY: vst-audit vst-projects
vst_options = $${VST_ROOT:+--root "$$VST_ROOT"} $(if $(filter 1,$(DETAILS)),--details)
vst-audit: ## List Intel-only Mac VSTs and native build options
	@python3 scripts/vst_audit.py $(vst_options)

vst-projects: ## Match VSTs to Live sets under PROJECTS (default ~/Projects)
	@python3 scripts/vst_audit.py $(vst_options) --projects "$${PROJECTS:-$$HOME/Projects}"
