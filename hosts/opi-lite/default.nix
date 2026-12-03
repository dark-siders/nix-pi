{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware.nix
    ./no-efi.nix
    ./modules/memory.nix
    ./modules/network.nix
    ./modules/system.nix
    ./modules/workarounds.nix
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

  system.stateVersion = "26.11";

  # В NixOS 26.11 nixos-generate-config безусловно тянет bcachefs-tools
  # -> rust-bindgen -> clang -> compiler-rt, а compiler-rt для armv7l
  # не собирается (ошибка ассемблера GCC 16 в divdf3.S). На готовой
  # плате утилита не нужна: конфигурация задаётся декларативно.
  system.tools.nixos-generate-config.enable = false;
}
