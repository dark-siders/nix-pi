{ config, lib, pkgs, ... }:

{
  # --- Память: 512 МБ ОЗУ ----------------------------------------------
  zramSwap = {
    enable = true;
    memoryPercent = 100;
    algorithm = "zstd";
  };

  # Дисковый swap на пики при переключении поколений.
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 1024; # MiB
    }
  ];

  # --- Экономия места и времени сборки ----------------------------------
  documentation.enable = false;
  documentation.nixos.enable = false;
  documentation.man.enable = false;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 3d";
  };
  nix.settings.auto-optimise-store = true;
}
