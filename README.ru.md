<p align="center">
  <img alt="UUID для Defold" src=".github/media/banner.png" width="100%">
</p>

<p align="center">
  <a href="https://github.com/maningame/defold-uuid/releases"><img alt="Release" src="https://img.shields.io/github/v/release/maningame/defold-uuid?style=flat-square&label=release&color=FFD100"></a>
  <img alt="Defold 1.9.2+" src="https://img.shields.io/badge/Defold-1.9.2%2B-111314?style=flat-square">
  <img alt="Android, iOS, HTML5, macOS, Windows, Linux" src="https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20HTML5%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-111314?style=flat-square">
  <img alt="MIT" src="https://img.shields.io/badge/license-MIT-111314?style=flat-square">
</p>

<p align="center"><a href="README.md">English</a> · <b>Русский</b></p>

UUID для Defold: случайный v4 прямо из системного криптостойкого источника и v5 по SHA-1 от имени. Своего
генератора и затравки нет, поэтому по выданным id следующие не вычислить, а на разных устройствах они не
повторяются.

| | |
|---|---|
| Стандарт | [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562): версии 4 и 5 |
| Defold | 1.9.2 и новее |
| Платформы | Android, iOS, HTML5, macOS, Windows, Linux · на остальных `uuid.v4()` бросает ошибку, остальное работает |
| Зависимости | нет |

## Подключение

В `game.project` → **Project → Dependencies**, затем **Project → Fetch Libraries**:

```ini
https://github.com/maningame/defold-uuid/archive/refs/tags/1.0.0.zip
```

## Быстрый старт

```lua
local id = uuid.v4() --> "3b241101-e2bb-4255-8caf-4136c566a962"

-- Одинаковые пространство имён и имя дают одинаковый id на любом устройстве
local level_id = uuid.v5(uuid.NAMESPACE_URL, "https://example.com/levels/12")

if not uuid.is_valid(saved_id) then
  saved_id = uuid.v4()
end
```

## Настройка

Настраивать нечего: ни настроек `game.project`, ни манифестов, ни ресурсов.

## API

| Функция | Что делает |
|---|---|
| `uuid.v4()` | Случайный uuid версии 4 |
| `uuid.v5(namespace, name)` | Uuid версии 5 от имени: SHA-1 от пространства имён и байтов имени. Имя хешируется как есть, UTF-8 не нормализуется |
| `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500` | Стандартные пространства имён для v5 |
| `uuid.NIL`, `uuid.MAX` | `00000000-…` и `ffffffff-…` |
| `uuid.is_valid(value)` | `true` для канонической записи из 36 знаков в любом регистре. Фигурные скобки, `urn:uuid:` и запись без дефисов не принимаются |
| `uuid.version(value)` | Номер версии или `nil` для вариантов не по RFC (`NIL`, `MAX`) и для строк, которые не uuid |
| `uuid.parse(value)` | 16 байт для компактного хранения или `nil, сообщение` |
| `uuid.format(bytes)` | 16 байт обратно в строку |

- На выходе всегда нижний регистр с дефисами, на входе регистр любой.
- Аргумент не того типа или неверное пространство имён в v5 вызывает ошибку. `is_valid`, `version` и `parse`
  рассчитаны на внешние данные и не падают.
- Подсказки редактора: `uuid/api/uuid.script_api`. Все вызовы на одном экране: `example/`.

## Откуда берётся случайность

| Платформа | Источник |
|---|---|
| Android | `arc4random_buf` (ChaCha20 с затравкой от ядра) |
| iOS, macOS | `arc4random_buf` |
| Linux | `getrandom`, на ядрах старше 3.17 — `/dev/urandom` |
| Windows | `BCryptGenRandom` |
| HTML5 | `crypto.getRandomValues` |

Если источник отказал, `uuid.v4()` бросает ошибку, а не переходит на слабый генератор. Один вызов занимает около
1 мкс на Linux и в браузере, 2 мкс в HTML5-сборке с потоками.

## Тесты

- `test/host.sh` собирает расширение под Lua 5.1 и LuaJIT на Linux и прогоняет: 186 эталонов v5 от Python
  `uuid.uuid5` (`tools/gen_vectors.py`), миллион v4 на повторы и равновесие битов, фаззинг разбора под ASan и
  UBSan.
- В движке: запустить этот проект с `--config=test.exit=1`, код выхода 0 — всё прошло. Проверено на Defold 1.9.2,
  1.13.1 и 1.14.0 под Linux и на 1.13.1 в HTML5 с потоками и без.

## Лицензия

MIT © Maningame. Сделано в [Maningame](https://github.com/maningame).

<sub>Android robot in the banner is reproduced from work created and shared by Google, CC BY 3.0. HTML5 logo in the banner by W3C, CC BY 3.0.</sub>
