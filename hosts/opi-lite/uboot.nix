{ pkgs, lib, ... }:

# Orange Pi Lite v1.1 — Allwinner H3 (ARMv7), SPL/U-Boot без TF-A.
#
# Стандартная разметка sunxi под 256+ МиБ ОЗУ отводит под сжатое ядро
# ровно 16 МиБ: kernel_addr_r=0x42000000, fdt_addr_r=0x43000000.
# Ядро 6.12.120 из NixOS 26.11 весит ~16.9 МиБ и перекрывает адрес FDT.
# U-Boot грузит FDT последним и затирает хвост zImage, booti падает, после
# чего U-Boot молча пробует следующую запись меню — в итоге грузится
# старое поколение. Даём ядру 24 МиБ и сдвигаем остальные адреса,
# сохраняя общий размер области bootm (160 МиБ).
(pkgs.buildUBoot {
  defconfig = "orangepi_lite_defconfig";
  extraMeta.platforms = [ "armv7l-linux" ];
  filesToInstall = [ "u-boot-sunxi-with-spl.bin" ];
}).overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace include/configs/sunxi-common.h \
      --replace-fail 'SDRAM_OFFSET(3000000)' 'SDRAM_OFFSET(3800000)' \
      --replace-fail 'SDRAM_OFFSET(3100000)' 'SDRAM_OFFSET(3900000)' \
      --replace-fail 'SDRAM_OFFSET(3200000)' 'SDRAM_OFFSET(3A00000)' \
      --replace-fail 'SDRAM_OFFSET(3300000)' 'SDRAM_OFFSET(3B00000)' \
      --replace-fail 'SDRAM_OFFSET(3400000)' 'SDRAM_OFFSET(3C00000)'
  '';
})
