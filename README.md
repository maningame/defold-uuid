<p align="center">
  <img alt="UUID for Defold" src=".github/media/banner.png" width="100%">
</p>

<p align="center">
  <a href="https://github.com/maningame/defold-uuid/releases"><img alt="Release" src="https://img.shields.io/github/v/release/maningame/defold-uuid?style=flat-square&label=release&color=FFD100"></a>
  <img alt="Defold 1.9.2+" src="https://img.shields.io/badge/Defold-1.9.2%2B-111314?style=flat-square">
  <img alt="Android, iOS, HTML5, macOS, Windows, Linux" src="https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20HTML5%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-111314?style=flat-square">
  <img alt="MIT" src="https://img.shields.io/badge/license-MIT-111314?style=flat-square">
</p>

<p align="center"><b>English</b> · <a href="README.ru.md">Русский</a></p>

UUIDs for Defold: random v4 straight from the operating system's secure random source, and name-based v5 over
SHA-1. There is no seed and no generator of its own, so ids can't be predicted from earlier ones. A v4 id has 122
random bits: a repeat is possible in theory, but among a billion ids its chance is about 10⁻¹⁹.

| | |
|---|---|
| Standard | [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562): versions 4 and 5 |
| Defold | 1.9.2 and newer |
| Platforms | Android, iOS, HTML5, macOS, Windows, Linux · elsewhere `uuid.v4()` raises an error, the rest works |
| Requires | nothing |

## Install

Add to `game.project` → **Project → Dependencies**, then **Project → Fetch Libraries**:

```ini
https://github.com/maningame/defold-uuid/archive/refs/tags/1.0.1.zip
```

## Quick start

```lua
local id = uuid.v4() --> "3b241101-e2bb-4255-8caf-4136c566a962"

-- The same namespace and name give the same id on every device
local level_id = uuid.v5(uuid.NAMESPACE_URL, "https://example.com/levels/12")

if not uuid.is_valid(saved_id) then
  saved_id = uuid.v4()
end
```

## Setup

Nothing to set up: no `game.project` settings, manifests or resources.

## API

| Function | What it does |
|---|---|
| `uuid.v4()` | Random UUID, version 4 |
| `uuid.v5(namespace, name)` | Name-based UUID, version 5: SHA-1 of the namespace and the name bytes. Both are strings, a number raises an error. The name is hashed as is, without UTF-8 normalization |
| `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500` | Standard namespaces for v5 |
| `uuid.NIL`, `uuid.MAX` | `00000000-…` and `ffffffff-…` |
| `uuid.is_valid(value)` | `true` for the canonical 36-character form in any case, whatever the version. Braces, `urn:uuid:` and the form without dashes are rejected |
| `uuid.version(value)` | Version number, or `nil` for non-RFC variants (`NIL`, `MAX`) and for anything that is not a UUID |
| `uuid.parse(value)` | 16 raw bytes for compact storage, or `nil, message` |
| `uuid.format(bytes)` | 16 bytes back to a string |

- Output is always lowercase with dashes, input may be in any case.
- A wrong argument type or a bad v5 namespace raises an error. `is_valid`, `version` and `parse` are meant for
  external data and never raise.
- `uuid.is_valid(id)` checks only the format, `NIL` and a v1 id pass too. `uuid.version(id) == 4` means a version 4
  id with the RFC variant.
- Pass numeric ids to v5 as the original strings, the way the server sent them. In Lua `tostring(100000000000001)` is
  `"1e+14"`, the same as for its neighbours, so `tostring` before the call doesn't help.
- Editor hints: `uuid/api/uuid.script_api`. Every call on one screen: `example/`.

## Examples

```lua
-- Installation id: created once, then read from the save
local path = sys.get_save_file("my_game", "install")
local install = sys.load(path)
if uuid.version(install.id) ~= 4 then
  install.id = uuid.v4()
  sys.save(path, install)
end

-- Id of an item in the inventory: two identical swords differ by it
local item = { id = uuid.v4(), kind = "sword" }

-- Idempotency key: one per purchase, a retry sends the same key, and the server doesn't charge twice
local headers = { ["Idempotency-Key"] = uuid.v4() }
local function send(callback)
  http.request("https://example.com/buy", "POST", callback, headers, body)
end

-- Deterministic id: your own namespace (generate it once and keep it in the code) and a name
local GAME = "0b6a2c1e-7a55-4d0c-9a53-3f0e6b1c8d24"
local player_id = uuid.v5(GAME, "player:100000000000001")

-- Compact storage: 16 bytes instead of 36 characters
local bytes = uuid.parse(player_id)
local same_id = uuid.format(bytes)
```

A UUID is an identifier, not a secret. Don't use it on its own as a password, an access token or a proof of who the
player is, and don't store secrets in it: a v5 id is computed by anyone who knows the namespace and the name.

## Where the randomness comes from

| Platform | Source | If the source fails |
|---|---|---|
| Android | `arc4random_buf` (ChaCha20 seeded by the kernel) | the system terminates the game |
| iOS, macOS | `arc4random_buf` | the system terminates the game |
| Linux | `getrandom`; `/dev/urandom` if the kernel is older than 3.17 or a sandbox blocks `getrandom` | `uuid.v4()` raises an error |
| Windows | `BCryptGenRandom` | `uuid.v4()` raises an error |
| HTML5 | `crypto.getRandomValues` | a JavaScript exception stops the game, `pcall` doesn't catch it |

There is no fallback to a weaker generator on any platform. Failures are exotic: every browser with WebAssembly has
`crypto.getRandomValues`, and the system sources work from boot. One call takes about 1 µs on Linux, 1–2 µs in the
browser and 3 µs in the threaded HTML5 build.

## Tests

- `test/host.sh` builds the extension for Lua 5.1 and LuaJIT on Linux and runs: 192 v5 vectors from Python's
  `uuid.uuid5` (`tools/gen_vectors.py`), a million v4 ids checked for repeats and bit balance, parser fuzzing,
  a shorter run under ASan and UBSan, and failures of the Linux random source. One check: `test/host.sh asan`.
- In the engine: run this project with `--config=test.exit=1`, exit code 0 means everything passed. Checked on
  Defold 1.9.2 and 1.14.2 on Linux, on 1.14.2 in HTML5 with and without threads and in the Windows build under Wine.
- Android, iOS, macOS and Linux arm64 are built in CI, but the tests were not run there.

## License

MIT © Maningame. Made by [Maningame](https://github.com/maningame).

<sub>Android robot in the banner is reproduced from work created and shared by Google, CC BY 3.0. HTML5 logo in the banner by W3C, CC BY 3.0.</sub>
