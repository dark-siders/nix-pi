{ config, lib, pkgs, ... }:

{
  # DHCP на любом проводном интерфейсе — имя USB-адаптера неважно.
  networking.useDHCP = false; # networkd сам занимается DHCP
  systemd.network = {
    enable = true;
    wait-online.anyInterface = true;
    networks."10-usb-ethernet" = {
      matchConfig.Name = [ "en*" "eth*" ];
      DHCP = "yes";
    };
  };

  services.resolved.enable = true;
}
