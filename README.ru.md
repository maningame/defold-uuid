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
генератора и затравки нет, поэтому по выданным id следующие не вычислить. В v4 122 случайных бита: повтор возможен
теоретически, но на миллиард id его вероятность — около 10⁻¹⁹.

| | |
|---|---|
| Стандарт | [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562): версии 4 и 5 |
| Defold | 1.9.2 и новее |
| Платформы | Android, iOS, HTML5, macOS, Windows, Linux · на остальных `uuid.v4()` бросает ошибку, остальное работает |
| Зависимости | нет |

## Подключение

В `game.project` → **Project → Dependencies**, затем **Project → Fetch Libraries**:

```ini
https://github.com/maningame/defold-uuid/archive/refs/tags/1.0.1.zip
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
| `uuid.v5(namespace, name)` | Uuid версии 5 от имени: SHA-1 от пространства имён и байтов имени. Оба аргумента — строки, число вызывает ошибку. Имя хешируется как есть, UTF-8 не нормализуется |
| `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500` | Стандартные пространства имён для v5 |
| `uuid.NIL`, `uuid.MAX` | `00000000-…` и `ffffffff-…` |
| `uuid.is_valid(value)` | `true` для канонической записи из 36 знаков в любом регистре, версия любая. Фигурные скобки, `urn:uuid:` и запись без дефисов не принимаются |
| `uuid.version(value)` | Номер версии или `nil` для вариантов не по RFC (`NIL`, `MAX`) и для строк, которые не uuid |
| `uuid.parse(value)` | 16 байт для компактного хранения или `nil, сообщение` |
| `uuid.format(bytes)` | 16 байт обратно в строку |

- На выходе всегда нижний регистр с дефисами, на входе регистр любой.
- Аргумент не того типа или неверное пространство имён в v5 вызывает ошибку. `is_valid`, `version` и `parse`
  рассчитаны на внешние данные и не падают.
- `uuid.is_valid(id)` проверяет только формат: `NIL` и id версии 1 тоже подходят. `uuid.version(id) == 4` — это id
  версии 4 с вариантом по RFC.
- Числовые id передавайте в v5 исходными строками, как их прислал сервер. В Lua `tostring(100000000000001)` — это
  `"1e+14"`, как и у соседних чисел, поэтому `tostring` перед вызовом не поможет.
- Подсказки редактора: `uuid/api/uuid.script_api`. Все вызовы на одном экране: `example/`.

## Примеры

```lua
-- Id установки: создаётся один раз, дальше читается из сохранения
local path = sys.get_save_file("my_game", "install")
local install = sys.load(path)
if uuid.version(install.id) ~= 4 then
  install.id = uuid.v4()
  sys.save(path, install)
end

-- Id предмета в инвентаре: по нему различаются два одинаковых меча
local item = { id = uuid.v4(), kind = "sword" }

-- Ключ идемпотентности: один на покупку, повтор шлёт тот же ключ, и сервер не спишет деньги дважды
local headers = { ["Idempotency-Key"] = uuid.v4() }
local function send(callback)
  http.request("https://example.com/buy", "POST", callback, headers, body)
end

-- Детерминированный id: своё пространство имён (создать один раз и хранить в коде) и имя
local GAME = "0b6a2c1e-7a55-4d0c-9a53-3f0e6b1c8d24"
local player_id = uuid.v5(GAME, "player:100000000000001")

-- Компактное хранение: 16 байт вместо 36 знаков
local bytes = uuid.parse(player_id)
local same_id = uuid.format(bytes)
```

UUID — идентификатор, а не секрет. Не используйте его сам по себе как пароль, токен доступа или доказательство, что
это тот самый игрок, и не храните в нём секреты: v5 вычислит любой, кто знает пространство имён и имя.

## Откуда берётся случайность

| Платформа | Источник | Если источник отказал |
|---|---|---|
| Android | `arc4random_buf` (ChaCha20 с затравкой от ядра) | система завершает игру |
| iOS, macOS | `arc4random_buf` | система завершает игру |
| Linux | `getrandom`; `/dev/urandom`, если ядро старше 3.17 или `getrandom` закрыт песочницей | `uuid.v4()` бросает ошибку |
| Windows | `BCryptGenRandom` | `uuid.v4()` бросает ошибку |
| HTML5 | `crypto.getRandomValues` | исключение JavaScript останавливает игру, `pcall` его не ловит |

Перехода на слабый генератор нет ни на одной платформе. Отказы — экзотика: `crypto.getRandomValues` есть в каждом
браузере с WebAssembly, а системные источники работают с загрузки. Один вызов занимает около 1 мкс на Linux,
1–2 мкс в браузере и 3 мкс в HTML5-сборке с потоками.

## Тесты

- `test/host.sh` собирает расширение под Lua 5.1 и LuaJIT на Linux и прогоняет: 192 эталона v5 от Python
  `uuid.uuid5` (`tools/gen_vectors.py`), миллион v4 на повторы и равновесие битов, фаззинг разбора, прогон
  покороче под ASan и UBSan и отказы источника случайности Linux. Одна проверка: `test/host.sh asan`.
- В движке: запустить этот проект с `--config=test.exit=1`, код выхода 0 — всё прошло. Проверено на Defold 1.9.2 и
  1.14.2 под Linux, на 1.14.2 в HTML5 с потоками и без и в сборке для Windows под Wine.
- Android, iOS, macOS и Linux arm64 собираются в CI, но тесты там не запускались.

## Лицензия

MIT © Maningame. Сделано в [Maningame](https://github.com/maningame).

<sub>Android robot in the banner is reproduced from work created and shared by Google, CC BY 3.0. HTML5 logo in the banner by W3C, CC BY 3.0.</sub>
