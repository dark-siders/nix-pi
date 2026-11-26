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
nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

home-manager = {
  url = "github:nix-community/home-manager/release-25.11";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Правила:

- только стабильные ветки, не unstable;
- номер `nixos-XX.YY` и `release-XX.YY` должен совпадать;
- после смены версий выполните `nix flake update`;
- `system.stateVersion` в `hosts/opi-lite/default.nix` и
  `home.stateVersion` в `home/default.nix` обычно задают при первой установке;
  менять их при апгрейде следует осознанно.

### 2.6. Что менять не нужно

Для этой же платы Orange Pi Lite v1.1 (H3) не трогайте:

- `hosts/opi-lite/hardware.nix` — ядро 6.12, DTB
  `sun8i-h3-orangepi-lite.dtb`, консоли `ttyS0` и `tty1`;
- `hosts/opi-lite/uboot.nix` — `orangepi_lite_defconfig`;
- `hosts/opi-lite/sd-image.nix` — SPL в 8 КБ, FAT 64 МБ, отключение
  firmware Raspberry Pi;
- `hosts/opi-lite/modules/network.nix` — DHCP через `systemd-networkd`;
- `hosts/opi-lite/modules/memory.nix` — zram, swap и GC.

Если плата другая, меняются DTB, defconfig U-Boot и, возможно, тип образа —
это отдельная задача.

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

Получится файл примерно 2,3 ГБ с двумя разделами: FAT32 64 МБ и ext4
примерно 2,2 ГБ.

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

---

## 7. Частые ошибки

| Симптом | Причина |
|---|---|
| `lacks a signature by a trusted key` | пользователя нет в `nix.settings.trusted-users` на плате |
| `Permission denied` при создании `system-2-link` | забыли `--sudo` |
| `ssh: connect to host localhost port 22: Connection refused` | лишний `--build-host localhost` |
| `platform mismatch armv7l/x86_64` | конфигурация собирается не как кросс; проверьте `hostPlatform` и `buildPlatform` в `flake.nix` |
| плата не загружается | проверьте DTB в `hardware.nix` и SPL в начале карты |

---

## 8. Правила проекта

- софт ставится только через конфигурацию, не через `nix-env` или `nix profile`;
- только стабильные ветки NixOS и Home Manager;
- после правок выполнять `git add .`;
- коммит создавать только по явной просьбе.
