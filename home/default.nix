{ config, pkgs, lib, ... }:

{
  home.username = "darkside";
  home.homeDirectory = "/home/darkside";
  home.stateVersion = "26.11";

  # --- Минималистичный консольный профиль -------------------------------
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      ll = "ls -la";
      ".." = "cd ..";
    };
  };

  programs.tmux = {
    enable = true;
    shortcut = "a";
    baseIndex = 1;
    mouse = true;
  };

  # Neovim в nixos-25.11 не собирается кросс-компиляцией (nlua0), поэтому vim.
  programs.vim = {
    enable = true;
    defaultEditor = true;
    packageConfigurable = pkgs.vim;
    extraConfig = ''
      set number
      set termguicolors
    '';
  };

  programs.git = {
    enable = true;
    settings.user = {
      name = "darkside";
      email = "darkside@example.com"; # заглушка, заменить при необходимости
    };
  };

  home.packages = with pkgs; [
    btop
    curl
    bat
    fzf
    htop
    # fastfetch в 26.11 жёстко тянет efl -> ghostscript и
    # imagemagick -> libultrahdr, которые не собираются под armv7l
    # (GCC 16 / кросс-сборка). Вернуть, когда починят в nixpkgs.
    # fastfetch
  ];
}
