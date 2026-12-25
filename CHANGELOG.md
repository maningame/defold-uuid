# Changelog

## 1.0.1 — 2026-12-25

- Fixed: `uuid.v5` and `uuid.format` accepted numbers and converted them to strings. Lua keeps 14 digits, so
  `100000000000000` and `100000000000001` gave the same id. Now a number raises an error, like any other type that is
  not a string. Results for strings are the same. **If you passed numbers to `uuid.v5`**, pass the original string;
  for integers up to 14 digits `tostring(n)` gives the same id as before.
- Linux: `/dev/urandom` is used when a sandbox blocks `getrandom` (EPERM), before that `uuid.v4()` raised an error.
- README: what happens on each platform when the random source fails, examples, the chance of a repeat.
- Tests: wrong argument types, zero bytes, buffer boundaries, failures of the Linux random source. GitHub Actions:
  host tests and engine builds.

## 1.0.0 — 2026-11-09

First release.

- `uuid.v4()` — random UUID from the system CSPRNG: `arc4random_buf` on Android, iOS and macOS, `getrandom`
  on Linux, `BCryptGenRandom` on Windows, `crypto.getRandomValues` on HTML5. No seeding and no own generator.
- `uuid.v5(namespace, name)` — name-based UUID over SHA-1 from the engine SDK (`dmCrypt::HashSha1`).
- `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`, `uuid.NIL`, `uuid.MAX`.
- `uuid.is_valid`, `uuid.version`, `uuid.parse` (string to 16 bytes), `uuid.format` (16 bytes to string).
- Platforms without a known random source (consoles): `uuid.v4()` raises an error, the rest works.
- Defold 1.9.2 and newer.
