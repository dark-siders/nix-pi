{ lib, ... }:

{
  # Allwinner H3 (Orange Pi Lite v1.1) загружается через SPL/U-Boot, UEFI здесь нет.
  # Базовый профиль sd-образа всё равно кладёт efibootmgr/efivar в systemPackages,
  # а efivar 39 на 32-битном ARM помечен broken и реально не собирается (-Werror).
  # Заменяем оба пакета пустыми заглушками — утилиты всё равно бесполезны на плате.
  nixpkgs.overlays = [
    (final: _prev: {
      efivar = final.runCommand "efivar-stub" { } ''mkdir -p $out/bin'';
      efibootmgr = final.runCommand "efibootmgr-stub" { } ''mkdir -p $out/bin'';
    })
  ];
}
