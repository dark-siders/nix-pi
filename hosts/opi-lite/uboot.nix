{ pkgs, lib, ... }:

# Orange Pi Lite v1.1 — Allwinner H3 (ARMv7), SPL/U-Boot без TF-A.
pkgs.buildUBoot {
  defconfig = "orangepi_lite_defconfig";
  extraMeta.platforms = [ "armv7l-linux" ];
  filesToInstall = [ "u-boot-sunxi-with-spl.bin" ];
}
