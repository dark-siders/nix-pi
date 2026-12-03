# Адаптация проекта под другого пользователя

Инструкция для человека, который хочет использовать эту конфигурацию со своим
именем пользователя, SSH-ключом и именем хоста. Все пути указаны от корня
репозитория `nix-pi`.

Документ описывает плату **Orange Pi Lite v1.1** (Allwinner H3, `armv7l-linux`,
встроенный Ethernet 100 Мбит/с). В зависимости от ревизии платы ОЗУ может быть
512 МБ или 1 ГБ; настройки zram/swap подходят для обоих вариантов.

---

## 0. Полный цикл: от клона до карты памяти

1. Склонируйте репозиторий и перейдите в него:
   ```sh
   git clone <адрес репозитория> nix-pi
   cd nix-pi
   ```
   Готовых файлов `*.img` и `*.img.zst` в корне **не будет**: они перечислены
   в `.gitignore`.

2. Замените данные под себя: имя пользователя, публичный SSH-ключ и имя хоста.
   Список файлов — в разделе [2. Какие файлы менять](#2-какие-файлы-менять).
   Образ соберётся именно с вашими данными — менять что-то внутри уже готового
   `.img` не нужно.

3. Проверьте конфигурацию:
   ```sh
   git add .
   nix flake check --no-build
   ```

4. Соберите образ:
   ```sh
   nix build .#packages.x86_64-linux.sd-image -L
   ```
   После сборки в корне появится только симлинк `result`, ведущий в `/nix/store`.
   Внутри `result/sd-image/` будет сжатый файл `*.img.zst`.

5. Получите распакованный образ в корне проекта:
   ```sh
   IMG=$(find result/sd-image -name '*.img.zst' | head -1)
   cp "$IMG" nix-pi-lite.img.zst
   zstd -dc "$IMG" > nix-pi-lite.img
   ```

6. Запишите его на карту:
   ```sh
   lsblk
   sudo dd if=nix-pi-lite.img of=/dev/sdX bs=4M status=progress conv=fsync
   sync
   ```

7. После загрузки подключитесь по SSH:
   ```sh
   ssh <ваш-пользователь>@<имя-хоста-или-IP>
   ```

Подробности каждого шага — в следующих разделах.

---

## 1. Что нужно заранее

- x86_64-машина с Nix 2.x и включёнными `nix-command` и `flakes`;
- `git`, `zstd`, `lsblk`;
- карта памяти от 4 ГБ;
- публичный SSH-ключ будущего пользователя;
- доступ в интернет для загрузки входов flake.

_qemu/binfmt не нужны_: сборка кросс-компилируется с x86_64 в armv7l.

---

## 2. Какие файлы менять

### 2.1. Имя пользователя

Имя встречается в нескольких местах. Его нужно заменить везде, иначе
пользователь системы и конфигурация Home Manager разойдутся.

| Файл | Что менять |
|---|---|
| `flake.nix`, строка с `users.darkside` | `users.darkside = import ./home/default.nix;` → `users.ivan = ...` |
| `hosts/opi-lite/modules/system.nix` | `users.users.darkside` → `users.users.ivan`, `description = "ivan"` |
| `hosts/opi-lite/modules/system.nix` | `nix.settings.trusted-users` — добавить `ivan` рядом с `root` |
| `home/default.nix` | `home.username`, `home.homeDirectory` |
| `home/default.nix` | `programs.git.settings.user.name/email` |
| `README.md` | примеры команд подключения и деплоя |

Пример для пользователя `ivan`:

```nix
# flake.nix
users.ivan = import ./home/default.nix;
```

```nix
# hosts/opi-lite/modules/system.nix
nix.settings.trusted-users = [ "root" "ivan" ];

users.users.ivan = {
  isNormalUser = true;
  description = "ivan";
  extraGroups = [ "wheel" "networkmanager" "systemd-journal" ];
  openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... ivan@laptop"
  ];
};
```

```nix
# home/default.nix
home.username = "ivan";
home.homeDirectory = "/home/ivan";

programs.git.settings.user = {
  name = "ivan";
  email = "ivan@example.com";
};
```

### 2.2. SSH-ключ

В `hosts/opi-lite/modules/system.nix` замените строку в
`openssh.authorizedKeys.keys` на публичный ключ нового пользователя.

Получить его на его машине:

```sh
ssh-keygen -t ed25519 -C "ivan@laptop"
cat ~/.ssh/id_ed25519.pub
```

В конфиг вставляется целиком одна строка:

```nix
"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... ivan@laptop"
```

Можно указать несколько ключей — по одной строке на ключ. Приватный ключ
`id_ed25519` в конфиг вставлять нельзя.

### 2.3. Доверенные пользователи Nix

В `hosts/opi-lite/modules/system.nix`:

```nix
nix.settings.trusted-users = [ "root" "ivan" ];
```

Это обязательно. Без этого деплой с x86_64-хоста упадёт с ошибкой
`lacks a signature by a trusted key`.

### 2.4. Имя хоста

В `hosts/opi-lite/default.nix`:

```nix
networking.hostName = "ivan-pi";
```

Имя будет видно в DHCP/SSH. В командах подключения и деплоя тоже замените
старое имя или IP-адрес.

### 2.5. Версии NixOS

В `flake.nix`:

```nix
nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

home-manager = {
  url = "github:nix-community/home-manager/release-26.11";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Правила:

- только стабильные ветки, не unstable;
- номер `nixos-XX.YY` и `release-XX.YY` должен совпадать;
- после смены версий выполните `nix flake update`;
- `system.stateVersion` в `hosts/opi-lite/default.nix` и
  `home.stateVersion` в `home/default.nix` сейчас равны `"26.11"`;
  при первой установке их задают под используемую версию и меняют при
  апгрейде осознанно.

### 2.6. Что менять не нужно

Для этой же платы Orange Pi Lite v1.1 (H3) не трогайте:

- `hosts/opi-lite/hardware.nix` — ядро 6.12 (6.12.120), DTB
  `sun8i-h3-orangepi-lite.dtb`, консоли `ttyS0` и `tty1`;
- `hosts/opi-lite/uboot.nix` — `orangepi_lite_defconfig` и патч раскладки
  памяти (24 МиБ под сжатое ядро): это важно для загрузки 26.11;
- `hosts/opi-lite/sd-image.nix` — SPL в 8 КБ, FAT 64 МБ, отключение
  firmware Raspberry Pi и список ФС `ext4`/`vfat`;
- `hosts/opi-lite/modules/network.nix` — DHCP через `systemd-networkd`;
- `hosts/opi-lite/modules/memory.nix` — zram, swap и GC;
- `hosts/opi-lite/default.nix` — `system.stateVersion` и отключённый
  `nixos-generate-config`;
- `home/default.nix` — `home.stateVersion` и закомментированный `fastfetch`.

Если плата другая, меняются DTB, defconfig U-Boot и, возможно, тип образа —
это отдельная задача.

### 2.7. Обходы сборки под 26.11

Эти правки нужны только потому, что часть пакетов 26.11 не собирается
кросс-компиляцией под 32-битный armv7l. Удалять их без проверки не стоит.

| Где | Что сделано | Почему |
|---|---|---|
| `hosts/opi-lite/default.nix` | `system.tools.nixos-generate-config.enable = false;` | `nixos-generate-config` тянет `bcachefs-tools` → `rust-bindgen` → `clang` → `compiler-rt`, а `compiler-rt` под armv7l падает в ассемблере GCC 16 |
| `hosts/opi-lite/modules/workarounds.nix` | оверлей с заменой `if(ASO and FALSE)` на `if(ASO AND FALSE)` | `libmad 0.16.5` не проходит проверки CMake 4 |
| `home/default.nix` | `fastfetch` закомментирован | `fastfetch` жёстко тянет `efl → ghostscript` и `imagemagick → libultrahdr`; оба не собираются под armv7l/GCC 16 |
| `hosts/opi-lite/uboot.nix` | `FDT_ADDR_R` и соседние адреса сдвинуты, ядру отведено 24 МиБ | ядро 6.12.120 больше 16 МиБ, стандартный `fdt_addr_r=0x43000000` перекрывает хвост zImage |
| `hosts/opi-lite/sd-image.nix` | `boot.supportedFilesystems = lib.mkForce [ "ext4" "vfat" ];` | `profiles/base.nix` включает xfs, а `xfsprogs 7.2.1` не собирается под 32-битный armv7l |

После исправлений в nixpkgs соответствующие обходы можно убрать, но только
после успешной полной сборки `nixosConfigurations.opi-lite.config.system.build.toplevel`.

---

## 3. Чек-лист перед сборкой

```sh
cd ~/nix-pi
git status
git add .
nix flake check --no-build
```

`warning: Git tree ... is dirty` безвреден, но `git add .` обязателен: flake
читает только проиндексированные файлы.

---

## 4. Сборка `.img` из flake

### 4.1. Собрать образ

```sh
nix build .#packages.x86_64-linux.sd-image -L
```

Результат — симлинк `result`. Сжатый файл лежит внутри:

```sh
find result/sd-image -name '*.img.zst'
```

Пример:

```text
result/sd-image/nixos-image-sd-card-...-armv7l-linux.img.zst
```

### 4.2. Распаковать в `.img`

```sh
IMG=$(find result/sd-image -name '*.img.zst' | head -1)
zstd -dc "$IMG" > nix-pi-lite.img
ls -lh nix-pi-lite.img
```

Если `zstd` не установлен:

```sh
nix shell nixpkgs#zstd --command zstd -dc "$IMG" > nix-pi-lite.img
```

Получится файл примерно 2,4 ГБ с двумя разделами: FAT32 64 МБ и ext4.

Файлы `*.img` и `*.img.zst` в корне репозитория перечислены в `.gitignore` и
**не версионируются**. После клонирования репозитория готовых образов там не
будет — их нужно получить описанными выше командами. Копия `nix-pi-lite.img.zst`
в корне делается только для удобства и не является частью репозитория.

### 4.3. Записать на карту памяти

```sh
lsblk
sudo dd if=nix-pi-lite.img of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

`/dev/sdX` — весь диск, а не раздел `/dev/sdX1`. Все данные на карте будут
удалены. Проверьте имя диска дважды.

---

## 5. Первый запуск

- встроенный Ethernet получает адрес по DHCP (`eth0`);
- консоль: UART0 `115200 8N1` или видеоконсоль `tty1`;
- имя хоста — то, что задали в `networking.hostName`;
- вход по SSH только по ключу, парольный вход отключён.

```sh
ssh ivan@192.168.88.20
```

Если имя хоста резолвится в сети:

```sh
ssh ivan@ivan-pi
```

Адрес платы можно узнать у DHCP-сервера или подключив UART/HDMI.

Имя SD-устройства может отличаться между загрузками: карта видна как
`/dev/mmcblk0` или `/dev/mmcblk1`. Корень монтируется по метке `NIXOS_SD`,
поэтому на работу системы это не влияет, но перед ручным `dd` сверяйтесь
с выводом `lsblk`.

---

## 6. Обновление системы по сети

Сборка идёт локально на x86_64-хосте, на плату копируется только готовый
closure:

```sh
nixos-rebuild switch --sudo \
  --flake .#opi-lite \
  --target-host ivan@192.168.88.20
```

Флаг `--sudo` обязателен: копирование идёт от пользователя, а замена
`/nix/var/nix/profiles/system` требует root.

Если менялось ядро или загрузчик, после деплоя перезагрузите плату:

```sh
ssh ivan@192.168.88.20 'sudo reboot'
```

Важно: `nixos-rebuild switch --target-host` обновляет `/boot` и
`extlinux.conf`, но **не пишет U-Boot в зазор перед первым разделом** SD-карты.
Если менялся `hosts/opi-lite/uboot.nix`, перезапишите карту свежим
`nix-pi-lite.img` или залейте новый `u-boot-sunxi-with-spl.bin` вручную:

```sh
scp /nix/store/<hash>-uboot-orangepi_lite_defconfig-armv7l-unknown-linux-gnueabihf-2026.10/u-boot-sunxi-with-spl.bin \
  ivan@192.168.88.20:/tmp/u-boot.bin
ssh ivan@192.168.88.20 \
  'sudo dd if=/tmp/u-boot.bin of=/dev/mmcblk0 bs=1024 seek=8 conv=notrunc && sync'
```

После ребута проверьте, что плата действительно ушла в новую генерацию:

```sh
ssh ivan@192.168.88.20 \
  'uname -r; nixos-version; readlink -f /run/current-system; systemctl --failed --no-legend'
```

Ожидаемо: ядро `6.12.120`, версия `26.11...`, путь `/run/current-system`
с именем `...-26.11...` и пустой список failed-юнитов.

---

## 7. Частые ошибки

| Симптом | Причина |
|---|---|
| `lacks a signature by a trusted key` | пользователя нет в `nix.settings.trusted-users` на плате |
| `Permission denied` при создании `system-2-link` | забыли `--sudo` |
| `ssh: connect to host localhost port 22: Connection refused` | лишний `--build-host localhost` |
| `platform mismatch armv7l/x86_64` | конфигурация собирается не как кросс; проверьте `hostPlatform` и `buildPlatform` в `flake.nix` |
| плата не загружается | проверьте DTB в `hardware.nix` и SPL в начале карты |
| сборка падает на `compiler-rt`/`rust-bindgen` | включён `nixos-generate-config`; в этой конфигурации он отключён |
| `libmad`: `Unknown arguments specified` | патч `libmad` в `modules/workarounds.nix` не применён (CMake 4) |
| сборка падает на `efl`, `ghostscript` или `libultrahdr` | включён `fastfetch`; в консольном профиле он закомментирован |
| сборка образа падает на `xfsprogs`: `conflicting types for libxfs_trans_mod_sb` | `xfsprogs 7.2.1` не собирается под armv7l; проверьте `boot.supportedFilesystems` в `sd-image.nix` |
| после ребута грузится предыдущая генерация, хотя `DEFAULT nixos-default` | старый U-Boot с окном 16 МиБ под ядро: zImage 6.12.120 перекрывает `fdt_addr_r`, `sysboot` молча уходит к следующей записи. Нужна исправленная раскладка из `uboot.nix` и новая прошивка загрузчика |
| `nixos-rebuild` завершился `EXIT=4`, в логе `Failed to reload user unit dbus-broker.service` | побочный эффект перезапуска пользовательских юнитов во время switch; проверьте состояние после ребута через `systemctl --failed` |

Если плата не стартует после замены U-Boot, распакованный образ всегда можно
записать заново: SPL и U-Boot уже находятся в зазоре 8 КБ от начала карты.

---

## 8. Правила проекта

- софт ставится только через конфигурацию, не через `nix-env` или `nix profile`;
- только стабильные ветки NixOS и Home Manager;
- после правок выполнять `git add .`;
- после изменения ядра или загрузчика — ребут и проверка генерации;
- коммит создавать только по явной просьбе.
