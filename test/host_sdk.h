// dmsdk stand-in for host tests (test/host.sh): Lua from the host, SHA-1 from OpenSSL instead
// of the engine's dmCrypt.

#include <lua.hpp>
#include <openssl/sha.h>

namespace dmCrypt
{
inline void HashSha1(const uint8_t* buf, uint32_t buflen, uint8_t* digest)
{
    SHA1(buf, buflen, digest);
}
} // namespace dmCrypt
