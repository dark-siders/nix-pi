# NixOS на Orange Pi Lite v1.1 (`nix-pi`)

Декларативная конфигурация NixOS на базе Flakes и Home Manager для Orange Pi Lite v1.1
(Allwinner H3, `armv7l-linux`, 1 ГБ ОЗУ — в системе видно около 970 МиБ, встроенный Ethernet 100 Мбит/с).

В репозитории осталась только одна целевая плата: `opi-lite`. Конфигурации для Lite 2 (H6)
больше нет — она не подходила для этой платы.

Имя хоста `nix-pi` и пользователь `darkside` в примерах ниже — значения по умолчанию.
Перед использованием под себя замените их:

- имя пользователя — в `flake.nix` (атрибут `users.darkside`), а также в
  `hosts/opi-lite/modules/system.nix` (`users.users.darkside`,
  `nix.settings.trusted-users`) и `home/default.nix` (`home.username`,
  `home.homeDirectory`);
- имя хоста — в `hosts/opi-lite/default.nix` (`networking.hostName`).

Подробная инструкция по адаптации под другого пользователя — имя, SSH-ключ, hostname,
а также полный цикл сборки образа для карты памяти:
[docs/customization.md](docs/customization.md).

## Что внутри

- стабильная ветка `nixos-26.11` и соответствующий `home-manager/release-26.11`;
- U-Boot 2026.10 из апстримного `orangepi_lite_defconfig` (SPL без TF-A, как положено для H3)
  с увеличенным окном под сжатое ядро — 24 МиБ вместо стандартных 16 МиБ;
- `extlinux.conf` и DTB `sun8i-h3-orangepi-lite.dtb` в образе;
- ядро `linuxPackages_6_12` (6.12.120), консоль `ttyS0,115200` и `tty1`, ZFS отключён;
- zram (zstd, 100 % ОЗУ) и дисковый swap `/var/lib/swapfile` (1024 МБ);
- еженедельный GC Nix (`--delete-older-than 3d`) и автооптимизация стора;
- DHCP через `systemd-networkd` на всех `en*`/`eth*` интерфейсах;
- пользователь из `flake.nix` с passwordless `sudo`, SSH-ключом и OpenSSH без пароля;
- минимальный консольный профиль Home Manager: zsh, tmux, vim, git, curl, bat, fzf, htop/btop;
- `nixos-generate-config` отключён: в 26.11 он тянет `bcachefs-tools` → `rust-bindgen` → `clang`,
  а `compiler-rt` для armv7l не собирается.

## 1. Особенности сборки

И SD-образ, и конфигурация `opi-lite` настроены на кросс-компиляцию:
сборка идёт на `x86_64-linux`, а результат предназначен для `armv7l-linux`.
Поэтому **никакая эмуляция armv7l (binfmt/qemu) не нужна** — ни для сборки образа,
ни для обновления системы по сети с `--target-host`.

Единственное требование к x86_64-хосту — доступ по SSH к плате по ключу пользователя,
указанного в `hosts/opi-lite/modules/system.nix`.

## 2. Сборка SD-образа

Перед сборкой замените в конфигурации имя пользователя, SSH-ключ и имя хоста
на свои — см. указание в начале этого файла и подробный порядок в
[docs/customization.md](docs/customization.md). Образ будет собран уже с вашими
данными; переделывать что-то внутри готового `.img` не нужно.

```sh
git add .
nix build .#packages.x86_64-linux.sd-image
ls -lh result/sd-image/
```

Nix положит сжатый файл `*.img.zst` в `result/sd-image/`. Сжатый образ — около 470 МиБ,
распакованный — около 2,4 ГБ. Оба файла в корне собраны из этой же конфигурации
и содержат U-Boot 2026.10 с исправленной раскладкой памяти.

Файлы `*.img` и `*.img.zst` в корне репозитория **не попадают в git** (они
перечислены в `.gitignore`) и существуют только в рабочей копии автора. Если вы
клонировали репозиторий, готовых образов в корне не будет — получите их сами:

```sh
IMG=$(find result/sd-image -name '*.img.zst' | head -1)
cp "$IMG" nix-pi-lite.img.zst
zstd -dc "$IMG" > nix-pi-lite.img
ls -lh nix-pi-lite.img nix-pi-lite.img.zst
```

Если `zstd` не установлен:

```sh
nix shell nixpkgs#zstd --command zstd -dc "$IMG" > nix-pi-lite.img
```

Подробности — в [docs/customization.md](docs/customization.md). Других образов
в репозитории нет.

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

SPL/U-Boot уже записан в зазор 8 КБ от начала образа, отдельно его прошивать не нужно.

## 4. Первый запуск и доступ

Значения ниже соответствуют конфигурации по умолчанию. Если вы изменили
`networking.hostName` в `hosts/opi-lite/default.nix` и имя пользователя в
`flake.nix`, используйте свои значения.

- Встроенный Ethernet получает адрес по DHCP на `eth0`.
- Консоль: UART0, 115200 8N1 (или обычная видеоконсоль `tty1`).
- Имя хоста: значение `networking.hostName` (`nix-pi` по умолчанию).
  Пользователь: имя из атрибута `users.<имя>` в `flake.nix` (`darkside` по умолчанию).
- SSH: `ssh <пользователь>@<hostname или IP>`, например `ssh ivan@ivan-pi`
  или `ssh ivan@192.168.88.20`. Ключ задаётся в
  `hosts/opi-lite/modules/system.nix`, парольный вход отключён.

## 5. Обновление системы по сети

Сборка идёт локально на x86_64-хосте (флаг `--build-host` не нужен), на плату копируется только готовый closure —
это важно при небольшом объёме ОЗУ на плате. Конфигурация `opi-lite` кросс-компилируется, поэтому qemu/binfmt не нужны:

```sh
nixos-rebuild switch --sudo \
  --flake .#opi-lite \
  --target-host <пользователь>@<адрес платы>
```

Пример для значений по умолчанию:

```sh
nixos-rebuild switch --sudo \
  --flake .#opi-lite \
  --target-host darkside@192.168.88.20
```

Флаг `--sudo` обязателен: копирование closure идёт от обычного пользователя, а замена
симлинка `/nix/var/nix/profiles/system` требует root. Этот пользователь должен быть в
`nix.settings.trusted-users` на плате — это настраивается в
`hosts/opi-lite/modules/system.nix`.

Вместо IP можно использовать имя хоста, если оно резолвится в вашей сети.

## 6. Заметки по загрузке и 26.11

Текущее состояние: плата загружается в 26.11 (ядро 6.12.120, генерация 3),
загрузчик на SD — U-Boot 2026.10 с исправленной раскладкой памяти.

- `nixos-rebuild switch --target-host` обновляет `/boot` и `extlinux.conf`,
  но **не перезаписывает U-Boot** в зазоре перед первым разделом SD-карты.
  Самый безопасный способ — перезаписать карту свежим `nix-pi-lite.img`.
  Если нужно заменить только загрузчик на уже работающей плате:

  ```sh
  scp /nix/store/<hash>-uboot-orangepi_lite_defconfig-armv7l-unknown-linux-gnueabihf-2026.10/u-boot-sunxi-with-spl.bin \
    darkside@192.168.88.20:/tmp/u-boot.bin
  ssh darkside@192.168.88.20 \
    'sudo dd if=/tmp/u-boot.bin of=/dev/mmcblk0 bs=1024 seek=8 conv=notrunc && sync'
  ```

  Перед ручной записью проверьте имя диска через `lsblk` — SD-устройство
  может быть как `/dev/mmcblk0`, так и `/dev/mmcblk1`. Корень монтируется
  по метке `NIXOS_SD`, поэтому смена имени системе не мешает, но для `dd`
  используйте актуальное имя.

- В стандартной разметке U-Boot для sunxi (256+ МиБ ОЗУ) под сжатое ядро
  отведено 16 МиБ (`kernel_addr_r=0x42000000`, `fdt_addr_r=0x43000000`).
  Ядро 6.12.x в 26.11 превышает этот лимит: U-Boot затирает хвост zImage
  при загрузке FDT, `booti` падает, а `sysboot` молча пробует следующую
  запись меню и уходит в предыдущее поколение. В `hosts/opi-lite/uboot.nix`
  окно под ядро увеличено до 24 МиБ, FDT/initrd сдвинуты выше.

- На минимальной конфигурации под armv7l есть обходы в
  `hosts/opi-lite/modules/workarounds.nix` (например, `libmad` для CMake 4),
  а `fastfetch` в `home/default.nix` закомментирован из-за проблемной
  цепочки `efl → ghostscript`/`imagemagick → libultrahdr` при кросс-сборке.

## 7. Проверка конфигурации

```sh
nix flake check --no-build
```
