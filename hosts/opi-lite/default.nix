{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware.nix
    ./no-efi.nix
    ./modules/memory.nix
    ./modules/network.nix
    ./modules/system.nix
  ];

  # Имя машины, видимое по DHCP/SSH.
  networking.hostName = "nix-pi";

  # Корневой раздел образа (extendOnBoot расширяет его при первом запуске).
  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
  };

  programs.zsh.enable = true;
  users.defaultUserShell = pkgs.zsh;

  i18n.defaultLocale = "C.UTF-8";
  time.timeZone = "Europe/Moscow";

  system.stateVersion = "25.11";
}
