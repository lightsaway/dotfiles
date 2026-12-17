{ config, pkgs, ... }:

{
  home.stateVersion = "24.05";

  # XDG Base Directories
  xdg.enable = true;

  # =========================================================================
  # Packages (cross-platform CLI tools)
  # =========================================================================
  home.packages = with pkgs; [
    # Core utilities
    coreutils
    findutils
    gnutar
    gnused
    moreutils
    gnugrep

    # Search & navigation
    ripgrep
    fd
    tree

    # Compression
    p7zip
    xz

    # Network
    wget
    gnupg
    openssh
    curlie          # better curl for API work

    # Dev tools
    jq
    yq-go
    watch
    zellij
    btop
    lazygit         # TUI for git
    lazydocker
    shellcheck
    shfmt
    age
    actionlint
    gitleaks
    lefthook
    bats
    bottom
    mise

    # Modern CLI replacements
    dust            # better du
    duf             # better df
    tldr            # quick command reference
    sd              # intuitive sed alternative
    procs           # modern ps replacement
    choose          # human-friendly cut/awk
    doggo           # user-friendly dig alternative
    gping           # ping with graph

    # Languages & build tools
    go
    gopls
    gotools
    delve
    golangci-lint
    gofumpt
    govulncheck
    neovim
    rustup
    uv        # Python toolchain (replaces pyenv + pip + venv + pipx)
    python3   # Default Python (uv can install others: uv python install 3.12)
    bun
    nodejs # CoC.nvim
    delta
    git-lfs

    # Cloud & infra
    awscli2
    kubectl

    # Media
    ffmpeg
    imagemagick

    # Rust tools (installed via Nix instead of cargo)
    aichat

    # Misc
    bc
    hyperfine       # CLI benchmarking
    glow            # terminal markdown renderer
    difftastic      # structural/syntax-aware diffs
  ];

  # =========================================================================
  # Program configurations
  # =========================================================================

  programs.home-manager.enable = true;

  # Share the same Git settings and local overrides as the portable install.
  programs.git = {
    enable = true;
    includes = [ { path = "${config.home.homeDirectory}/.dotfiles/git/config"; } ];
  };

  home.file.".local/bin/dotfiles".source = ../../scripts/dot.sh;

  # Zsh
  programs.zsh = {
    enable = true;

    dotDir = config.home.homeDirectory;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    oh-my-zsh = {
      enable = true;
      plugins = [ "git" "kubectl" "docker" "dotenv" "docker-compose" "tmux" ];
      # Theme handled by Starship (no oh-my-zsh theme)
    };

    initContent = ''
      source "$HOME/.dotfiles/shell/env.sh"
      source "$DOT_FOLDER/shell/interactive.sh"
      bindkey "\e\e[D" backward-word
      bindkey "\e\e[C" forward-word
      [[ -s "$BUN_INSTALL/_bun" ]] && source "$BUN_INSTALL/_bun"
      if [[ -f "$HOME/.extra" ]]; then source "$HOME/.extra"; fi
    '';
  };

  # FZF
  programs.fzf = {
    historyWidget.zsh.command = "";
    enable = true;
    enableZshIntegration = true;
  };

  # Bat (better cat)
  programs.bat = {
    enable = true;
  };

  # Eza (modern ls, replaces exa)
  programs.eza = {
    enable = true;
    icons = "auto";
    git = true;
    extraOptions = [
      "--group-directories-first"
    ];
  };

  # Direnv
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Atuin (shell history)
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
  };
  home.file.".config/atuin/config.toml".source = ../../terminals/atuin/config.toml;

  # Zoxide (modern cd, replaces autojump)
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  # Starship prompt
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
  };
  home.file.".config/starship.toml".source = ../../terminals/starship.toml;

  # Htop
  programs.htop.enable = true;

  # Use the live checkout so that plugin updates can write lazy-lock.json.
  xdg.configFile."nvim".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.dotfiles/nvim";

  # Vim
  programs.vim = {
    enable = true;
    defaultEditor = false;  # We set EDITOR in env.sh
    extraConfig = builtins.readFile ../../vim/vimrc;
  };

  # CoC.nvim settings (LSP client for vim)
  home.file.".vim/coc-settings.json".source = ../../vim/coc-settings.json;

  # Ammonite Scala REPL predef
  home.file.".ammonite/predef.sc".source = ../../predef.sc;

  # GitHub CLI
  programs.gh = {
    enable = true;
  };

  # =========================================================================
  # Terminal multiplexers
  # =========================================================================

  # Tmux
  programs.tmux = {
    enable = true;
    extraConfig = builtins.readFile ../../terminals/tmux/tmux.conf;
  };

  # Zellij (config managed via xdg file link)
  home.file.".config/zellij/config.kdl".source = ../../terminals/zellij/config.kdl;

  # =========================================================================
  # Terminal emulator configs
  # =========================================================================

  # Ghostty (config managed via xdg file link)
  home.file.".config/ghostty/config".source = ../../terminals/ghostty/config;
}
