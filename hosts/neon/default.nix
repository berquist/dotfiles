{
  self,
  pkgs,
  my-fonts,
  ...
}:
{
  imports = [
    ../common/global
  ];

  environment.systemPackages = with pkgs; [
    # cli/tui
    mosh
    # gui
  ];

  fonts.packages = [
    (my-fonts.defaultPackage.aarch64-darwin)
  ];

  homebrew = {
    brews = [
      # Nix unstable version is too old
      "container"
      "gcc"
      "mas"
    ];
    casks = [
      "avogadro"
      "discord"
      "domzilla-caffeine"
      "firefox"
      "plexamp"
      "qobuz"
      # Racket is packaged for macOS, but the bundled DrRacket doesn't start?
      "racket"
      # TODO macOS client not available from their Nix flake?
      "rex-app"
      "vlc"
      # TODO why not Nix?
      "zerotier-one"
      "zoom"
      # TODO waiting for version bump to 11
      "zotero"
    ];
    enable = true;
    masApps = {
      forScore = 363738376;
    };
  };

  nix = {
    package = pkgs.lixPackageSets.stable.lix;
    settings = {
      experimental-features = [
        "flakes"
        "nix-command"
      ];
      # Too many silent problems
      sandbox = false;
    };
  };

  nixpkgs = {
    hostPlatform = "aarch64-darwin";
    overlays = [
      (final: prev: {
        inherit (prev.lixPackageSets.stable)
          nixpkgs-review
          nix-eval-jobs
          nix-fast-build
          colmena
          ;
      })
    ];
  };

  programs = {
    direnv = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };
    gnupg.agent.enable = true;
  };

  system = {
    # Set Git commit hash for darwin-version.
    configurationRevision = self.rev or self.dirtyRev or null;
    keyboard = {
      enableKeyMapping = true;
      remapCapsLockToControl = true;
      # This is uncommented because it affects all keyboards, not just the
      # built-in one.
      #
      # swapLeftCommandAndLeftAlt = true;
    };
    primaryUser = "eric";
    # Used for backwards compatibility, please read the changelog before changing.
    # $ darwin-rebuild changelog
    stateVersion = 6;
  };
}
