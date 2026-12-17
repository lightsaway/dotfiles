{ pkgs, config, ... }:

{
  # The Determinate installer manages the daemon and its settings.
  nix.enable = false;

  # System-level packages (available to all users)
  environment.systemPackages = with pkgs; [
    vim
    git
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # macOS system defaults
  system.defaults = {
    NSGlobalDomain = {
      AppleShowAllExtensions = true;
      AppleInterfaceStyleSwitchesAutomatically = true;
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;
    };
    finder = {
      AppleShowAllExtensions = true;
      FXEnableExtensionChangeWarning = false;
      _FXShowPosixPathInTitle = true;
    };
    dock = {
      autohide = true;
      show-recents = false;
      tilesize = 48;
    };
    trackpad = {
      Clicking = true;
      TrackpadThreeFingerDrag = true;
    };
    CustomUserPreferences = {
      "com.googlecode.iterm2" = {
        PrefsCustomFolder = "${config.users.users.${config.system.primaryUser}.home}/.dotfiles/iterm2";
        LoadPrefsFromCustomFolder = true;
      };
    };
  };

  # Register shells
  environment.shells = [ pkgs.zsh pkgs.bash ];
  programs.zsh.enable = true;

  # Homebrew integration (for casks that Nix can't manage well)
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };

    taps = [];

    # Homebrew formulae that are macOS-only or better managed by brew
    brews = [
      "mas"

      # Version managers
      "jenv"
      "nvm"
      "tfenv"

      # Programming (JVM ecosystem)
      "sbt"
      "maven"
      "scala"
      "ammonite-repl"

      # Shell
      "bash"
      "bash-completion@2"
      "zsh"
      "zsh-completions"

      # Cloud & infra
      "helm"
      "kustomize"

      # Dev tools
      "mkcert"

      # Databases
      "postgresql@14"
      "mysql-client"
      "librdkafka"
    ];

    casks = [
      "font-hack-nerd-font"
      "font-fira-code"
      "iterm2"
      "appcleaner"
      "betterdisplay"
      "ghostty"
      "lookaway"
      "openmtp"
      "rsyncui"
      "stretchly"
      "utm"
      "obsidian"
      "raycast"
      "stats"
      "the-unarchiver"
      "keycastr"
    ];
  };

  # Used for backwards compatibility
  system.stateVersion = 5;
}
