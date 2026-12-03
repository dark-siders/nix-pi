{ config, lib, pkgs, ... }:

let
  uboot = pkgs.callPackage ./uboot.nix { };
in
{
  # Этот модуль подключается только при сборке SD-образа.
  # Универсальный sd-image-модуль включает hardware.enableAllHardware и тянет
  # прошивки Raspberry Pi — на H3 они не нужны.
  hardware.enableAllHardware = lib.mkForce false;

  # sd-image-armv7l-multiplatform импортирует profiles/base.nix, который
  # включает поддержку xfs и тянет xfsprogs. xfsprogs 7.2.1 не собирается
  # под 32-битный armv7l (конфликт long/int64_t), а на этой плате xfs не
  # нужен. Оставляем только ФС, которые реально используются образом.
  boot.supportedFilesystems = lib.mkForce [ "ext4" "vfat" ];

  sdImage = {
    firmwareSize = 64;
    compressImage = true;

    # Класть U-Boot и в FAT-раздел: удобно для ручной перепрошивки.
    # mkForce убирает стандартные Raspberry Pi firmware/U-Boot команды
    # из sd-image-armv7l-multiplatform.nix.
    populateFirmwareCommands = lib.mkForce ''
      cp ${uboot}/u-boot-sunxi-with-spl.bin firmware/u-boot-sunxi-with-spl.bin
    '';

    # Для sunxi SPL/U-Boot пишется в зазор перед первым разделом,
    # смещение 8 KiB от начала карты.
    postBuildCommands = ''
      dd if=${uboot}/u-boot-sunxi-with-spl.bin of=$img bs=1024 seek=8 conv=notrunc
    '';
  };
}
