{ config, lib, pkgs, ... }:

{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Пользователь может копировать локально собранные (неподписанные) пути
  # при деплое с x86_64-хоста через --target-host.
  nix.settings.trusted-users = [ "root" "darkside" ];

  # Удалённый деплой без ввода пароля.
  security.sudo.wheelNeedsPassword = false;

  users.users.darkside = {
    isNormalUser = true;
    description = "darkside";
    extraGroups = [ "wheel" "networkmanager" "systemd-journal" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHoLIEQQhCIE1c5Rz9eBKtE0J4hIqQ09JSO2djh9w2W7 darkside"
    ];
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "prohibit-password";
      PasswordAuthentication = false;
    };
  };
}
