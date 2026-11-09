# Changelog

## 1.0.0 — 2026-11-09

First release.

- `uuid.v4()` — random UUID from the system CSPRNG: `arc4random_buf` on Android, iOS and macOS, `getrandom`
  on Linux, `BCryptGenRandom` on Windows, `crypto.getRandomValues` on HTML5. No seeding and no own generator.
- `uuid.v5(namespace, name)` — name-based UUID over SHA-1 from the engine SDK (`dmCrypt::HashSha1`).
- `uuid.NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500`, `uuid.NIL`, `uuid.MAX`.
- `uuid.is_valid`, `uuid.version`, `uuid.parse` (string to 16 bytes), `uuid.format` (16 bytes to string).
- Platforms without a known random source (consoles): `uuid.v4()` raises an error, the rest works.
- Defold 1.9.2 and newer.
