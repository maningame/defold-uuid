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
SHA-1. There is no seed and no generator of its own, so ids can't be predicted from earlier ones and don't repeat
across devices.

| | |
|---|---|
| Standard | [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562): versions 4 and 5 |
| Defold | 1.9.2 and newer |
| Platforms | Android, iOS, HTML5, macOS, Windows, Linux · elsewhere `uuid.v4()` raises an error, the rest works |
| Requires | nothing |

## Install

Add to `game.project` → **Project → Dependencies**, then **Project → Fetch Libraries**:

```ini
https://github.com/maningame/defold-uuid/archive/refs/tags/1.0.0.zip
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
| `uuid.v5(namespace, name)` | Name-based UUID, version 5: SHA-1 of the namespace and the name bytes. The name is hashed as is, without UTF-8 normalization |
| `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500` | Standard namespaces for v5 |
| `uuid.NIL`, `uuid.MAX` | `00000000-…` and `ffffffff-…` |
| `uuid.is_valid(value)` | `true` for the canonical 36-character form in any case. Braces, `urn:uuid:` and the form without dashes are rejected |
| `uuid.version(value)` | Version number, or `nil` for non-RFC variants (`NIL`, `MAX`) and for anything that is not a UUID |
| `uuid.parse(value)` | 16 raw bytes for compact storage, or `nil, message` |
| `uuid.format(bytes)` | 16 bytes back to a string |

- Output is always lowercase with dashes, input may be in any case.
- A wrong argument type or a bad v5 namespace raises an error. `is_valid`, `version` and `parse` are meant for
  external data and never raise.
- Editor hints: `uuid/api/uuid.script_api`. Every call on one screen: `example/`.

## Where the randomness comes from

| Platform | Source |
|---|---|
| Android | `arc4random_buf` (ChaCha20 seeded by the kernel) |
| iOS, macOS | `arc4random_buf` |
| Linux | `getrandom`, `/dev/urandom` on kernels older than 3.17 |
| Windows | `BCryptGenRandom` |
| HTML5 | `crypto.getRandomValues` |

If the source fails, `uuid.v4()` raises an error rather than falling back to a weaker generator. One call takes
about 1 µs on Linux and in the browser, 2 µs in the threaded HTML5 build.

## Tests

- `test/host.sh` builds the extension for Lua 5.1 and LuaJIT on Linux and runs: 186 v5 vectors from Python's
  `uuid.uuid5` (`tools/gen_vectors.py`), a million v4 ids checked for repeats and bit balance, and parser fuzzing
  under ASan and UBSan.
- In the engine: run this project with `--config=test.exit=1`, exit code 0 means everything passed. Checked on
  Defold 1.9.2, 1.13.1 and 1.14.0 on Linux and on 1.13.1 in HTML5 with and without threads.

## License

MIT © Maningame. Made by [Maningame](https://github.com/maningame).

<sub>Android robot in the banner is reproduced from work created and shared by Google, CC BY 3.0. HTML5 logo in the banner by W3C, CC BY 3.0.</sub>
