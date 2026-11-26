# NixOS на Orange Pi Lite v1.1 (`nix-pi`)

Декларативная конфигурация NixOS на базе Flakes и Home Manager для Orange Pi Lite v1.1
(Allwinner H3, `armv7l-linux`, 1 ГБ ОЗУ — в системе видно около 970 МиБ, встроенный Ethernet 100 Мбит/с).

В репозитории осталась только одна целевая плата: `opi-lite`. Конфигурации для Lite 2 (H6)
больше нет — она не подходила для этой платы.

Подробная инструкция по адаптации под другого пользователя — имя, SSH-ключ, hostname,
а также полный цикл сборки образа для карты памяти:
[docs/customization.md](docs/customization.md).

## Что внутри

- стабильная ветка `nixos-25.11` и соответствующий `home-manager/release-25.11`;
- U-Boot из апстримного `orangepi_lite_defconfig` (SPL без TF-A, как положено для H3);
- `extlinux.conf` и DTB `sun8i-h3-orangepi-lite.dtb` в образе;
- ядро `linuxPackages_6_12`, консоль `ttyS0,115200` и `tty1`, ZFS отключён;
- zram (zstd, 100 % ОЗУ) и дисковый swap `/var/lib/swapfile` (1024 МБ);
- еженедельный GC Nix (`--delete-older-than 3d`) и автооптимизация стора;
- DHCP через `systemd-networkd` на всех `en*`/`eth*` интерфейсах;
- пользователь `darkside` с passwordless `sudo`, SSH-ключом и OpenSSH без пароля;
- минимальный консольный профиль Home Manager: zsh, tmux, vim, git, curl, bat, fzf, htop/btop.

## 1. Особенности сборки

И SD-образ, и конфигурация `opi-lite` настроены на кросс-компиляцию:
сборка идёт на `x86_64-linux`, а результат предназначен для `armv7l-linux`.
Поэтому **никакая эмуляция armv7l (binfmt/qemu) не нужна** — ни для сборки образа,
ни для обновления системы по сети с `--target-host`.

Единственное требование к x86_64-хосту — доступ по SSH к плате по ключу пользователя `darkside`.

## 2. Сборка SD-образа

```sh
nix build .#packages.x86_64-linux.sd-image
ls -lh result/sd-image/
```

Результат — сжатый файл `*.img.zst` внутри `result/sd-image/`.
Готовый распакованный образ для прошивки лежит в корне репозитория:
`nix-pi-lite.img` (Orange Pi Lite v1.1) и `nix-pi-lite.img.zst` (сжатая копия).
Других образов в репозитории нет.

## 3. Запись на карту памяти

```sh
lsblk                       # найдите нужный диск, например /dev/sdX
sudo dd if=nix-pi-lite.img of=/dev/sdX bs=4M status=progress conv=fsync
sync

# либо из сжатой копии:
zstd -dc nix-pi-lite.img.zst | \
  sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
```

⚠️ Укажите **весь диск** (`/dev/sdX`), а не раздел (`/dev/sdX1`). Все данные на карте будут удалены.
При первом запуске корневой раздел автоматически расширится на всю карту.

## 4. Первый запуск и доступ

- Встроенный Ethernet получает адрес по DHCP на `eth0`.
- Консоль: UART0, 115200 8N1 (или обычная видеоконсоль `tty1`).
- Имя хоста: `nix-pi`, пользователь: `darkside`.
- SSH: `ssh darkside@nix-pi` (ключ из `hosts/opi-lite/modules/system.nix`, парольный вход отключён).

## 5. Обновление системы по сети

Сборка идёт локально на x86_64-хосте (флаг `--build-host` не нужен), на плату копируется только готовый closure —
это важно при небольшом объёме ОЗУ на плате. Конфигурация `opi-lite` кросс-компилируется, поэтому qemu/binfmt не нужны:

```sh
nixos-rebuild switch --sudo \
  --flake .#opi-lite \
  --target-host darkside@192.168.88.20
```

Флаг `--sudo` обязателен: копирование closure идёт от пользователя `darkside`, а замена симлинка
`/nix/var/nix/profiles/system` требует root. Пользователь `darkside` должен быть в
`nix.settings.trusted-users` на плате — это уже настроено в `hosts/opi-lite/modules/system.nix`.

Адрес можно заменить на `nix-pi`, если имя хоста резолвится в вашей сети.

## Проверка конфигурации

```sh
nix flake check --no-build
```
