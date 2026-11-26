{ config, lib, pkgs, ... }:

{
  # --- Загрузчик и консоль ---------------------------------------------
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;
  boot.loader.generic-extlinux-compatible.configurationLimit = 5;
  boot.loader.timeout = 5;
  boot.consoleLogLevel = lib.mkDefault 7;

  # DTB sun8i-h3-orangepi-lite присутствует в ядре 6.12.
  boot.kernelPackages = lib.mkForce pkgs.linuxPackages_6_12;

  # UART0 (ttyS0) + локальная консоль.
  boot.kernelParams = lib.mkForce [
    "console=ttyS0,115200"
    "console=tty1"
  ];

  # DTB именно для H3 / Orange Pi Lite v1.1.
  # Имя указывается относительно плоского каталога dtbs ядра (без префикса allwinner).
  hardware.deviceTree.name = "sun8i-h3-orangepi-lite.dtb";

  # ZFS на 512 МБ ОЗУ не нужен и мешает сборке.
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # --- Сеть ------------------------------------------------------------
  # Встроенный Ethernet на H3 работает через dwmac-sun8i, SD — через sunxi-mmc.
  # USB-сетевые адаптеры оставляем на случай внешнего подключения.
  boot.initrd.availableKernelModules = [
    "sunxi-mmc"
    "dwmac-sun8i"
    "r8152"
    "asix"
    "ax88179_178a"
    "cdc_ether"
    "usbnet"
  ];
  boot.kernelModules = [
    "sunxi-mmc"
    "dwmac-sun8i"
    "r8152"
    "asix"
    "ax88179_178a"
    "cdc_ether"
    "usbnet"
  ];
}
