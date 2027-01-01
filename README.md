# Sound Blaster G6 Output for Linux

Переключение физического выхода Creative Sound BlasterX G6 между **наушниками**
и **динамиками** и управление Direct Mode: из терминала и с панели GNOME,
KDE Plasma 6 или COSMIC.

- основа (команда `g6-output` на Rust и правило udev) ставится всегда;
- виджет ставится только для вашей среды, обновляется и удаляется отдельно;
- фонового демона нет;
- установка в домашний каталог, root нужен только для правила udev;
- релизы собираются GitHub Actions при создании тега `v*`.

> Проект экспериментальный. USB-протокол G6 не документирован Creative и был
> восстановлен сообществом. Используйте на свой риск.

Документация для передачи проекта разработчику или AI-агенту: [HANDOFF.md](HANDOFF.md).

## Виджеты

Есть для GNOME Shell 48–50, KDE Plasma 6 и COSMIC 1.8. Левый клик переключает
выход, правый открывает меню с выбором выхода и Direct Mode.

Виджет GNOME скрывается, когда G6 отключён, и узнаёт о подключении из событий
udev. Виджеты KDE и COSMIC опрашивают устройство раз в пять секунд.
GNOME 48 и 49 заявлены по совместимости API и не тестировались.

Поддерживаемое устройство:

```text
Vendor ID:  041e
Product ID: 3256
Interface:  4
```

## Установка

Скачайте `soundblaster-g6-output-<version>-x86_64.tar.gz` из GitHub Releases:

```bash
tar -xzf soundblaster-g6-output-*.tar.gz
cd soundblaster-g6-output-*
./install.sh
```

Скрипт определяет среду по `XDG_CURRENT_DESKTOP` и ставит подходящий виджет.
Выбрать его можно и вручную:

```bash
./install.sh --widget kde       # gnome, kde или cosmic; можно повторить
./install.sh --widget none      # только команда и правило udev
```

После первой установки переподключите G6. Дальше зависит от среды:

- **GNOME:** выйдите из сеанса и войдите снова. Если значка нет, выполните
  `gnome-extensions enable soundblaster-g6-output@netherg.io`.
- **KDE:** добавьте виджет **G6 Output** на панель.
- **COSMIC:** добавьте **Sound Blaster G6 Output** в настройках панели.

Что куда ставится:

| Что | Куда |
|---|---|
| Команда | `~/.local/bin/g6-output` |
| Правило udev | `/etc/udev/rules.d/70-soundblaster-g6-output.rules` |
| Скрипт удаления | `~/.local/share/g6-output/uninstall.sh` |
| Виджет GNOME | `~/.local/share/gnome-shell/extensions/soundblaster-g6-output@netherg.io/` |
| Виджет KDE | `~/.local/share/plasma/plasmoids/io.github.netherguy4.G6Output/` |
| Виджет COSMIC | `~/.local/bin/g6-output-cosmic`, ярлык и иконка в `~/.local/share` |

## Обновление

Распакуйте новый релиз и снова запустите `./install.sh`. Он обновит команду и
все виджеты, которые уже стоят. Пароль нужен, только если изменилось правило
udev. Чтобы загрузилась новая версия виджета, выйдите из сеанса и войдите снова;
в KDE достаточно `systemctl --user restart plasma-plasmashell`.

Версии до 0.4.0 ставили расширение GNOME в любой среде. Если оно лишнее,
удалите его: `~/.local/share/g6-output/uninstall.sh --widget gnome`.

## Установка из исходников

Нужны только Rust и Cargo. `hidapi` собирается с чистым Rust-бэкендом
(`linux-native-basic-udev`), поэтому ни компилятор C, ни `pkg-config`, ни
заголовки libudev не требуются:

```bash
cargo build --locked --release
./install.sh
```

Апплет COSMIC собирается отдельно, ему нужен `libxkbcommon` с заголовками:

```bash
(cd cosmic && cargo build --locked --release)
./install.sh --widget cosmic
```

Чистый бэкенд выбран специально ради immutable-дистрибутивов: на Bluefin сборка идёт
прямо на хосте, без toolbox и без наслаивания пакетов.

## Использование CLI

```bash
g6-output set headphones
g6-output set speakers
g6-output toggle
g6-output direct [on|off|toggle]
g6-output status [--json]
g6-output doctor
```

`status` опрашивает устройство и печатает `headphones`, `speakers`,
`disconnected` либо `unknown`, поэтому переключение сторонней программой
отражается корректно. Локальный файл состояния остаётся только резервом на
случай отсоединённого устройства.

`status --json` печатает состояние для виджетов и скриптов и никогда не берёт
его из кеша:

```json
{"api":1,"version":"0.4.0","connected":true,"output":"headphones","direct":false,"error":null}
```

`api` меняется только при несовместимой правке формата. Если виджет и команда
из разных релизов не понимают друг друга, виджет просит запустить `install.sh`.

`toggle` тоже читает фактический выход, а не угадывает его — это же делает левый
клик по значку.

Каждая команда `set` подтверждается ответом устройства: если G6 применил не тот
режим, команда завершается ошибкой вместо ложного успеха.

`direct` без аргумента печатает `on` или `off`. Переключение Direct Mode
отключает SBX и открывает частоты 44.1–384 kHz; G6 при этом переподключается
по USB (~2.5 с), и команда ждёт подтверждения от устройства до 15 с.

## Удаление

```bash
~/.local/share/g6-output/uninstall.sh --widget kde   # только один виджет
~/.local/share/g6-output/uninstall.sh                # всё
```

Тот же `uninstall.sh` лежит в папке релиза. Полное удаление убирает все виджеты,
команду, локальное состояние и правило udev. После него иногда требуется
повторный вход в сеанс.

## Создание релиза

Workflow находится в `.github/workflows/release.yml`.

Проверка обычного push/PR:

- `cargo fmt`;
- `cargo clippy`;
- `cargo test`;
- release build;
- проверка, тесты и сборка апплета COSMIC;
- проверка Bash, JSON и синтаксиса расширения;
- тесты разбора `status --json`, установки и удаления;
- загрузка готового архива как Actions Artifact.

Публикация релиза:

```bash
git tag v0.4.0
git push origin v0.4.0
```

Версия в `Cargo.toml`, `cosmic/Cargo.toml`, `extension/metadata.json` и
`plasma/metadata.json` должна совпадать с тегом, иначе сборка остановится.

GitHub Actions создаст Release и приложит:

```text
soundblaster-g6-output-0.4.0-x86_64.tar.gz
soundblaster-g6-output@netherg.io.zip
io.github.netherguy4.G6Output.plasmoid
SHA256SUMS
```

## Структура

```text
src/main.rs                         Rust CLI и HID-команда
src/report.rs                       формат status --json
extension/                          виджет GNOME Shell
plasma/                             виджет KDE Plasma 6
cosmic/                             апплет COSMIC
packaging/*.rules                   udev-доступ к hidraw
install.sh / uninstall.sh           установка и удаление
scripts/package.sh                  упаковка релиза
tests/                              тесты виджетов и установки
.github/workflows/release.yml       CI и GitHub Release
```

## Ограничения

- поддерживается только Sound BlasterX G6 с PID `3256`;
- нет SBX, эквалайзера и других настроек;
- готовые сборки только для x86_64.
