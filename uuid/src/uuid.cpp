// UUIDs for Lua in Defold, RFC 9562: v4 from the system random source, v5 over SHA-1.
//
// There is no generator or state of our own: every v4 takes fresh bytes from the system, so
// later ids can't be derived from earlier ones and two game launches never repeat each other.
// Output strings are lowercase with dashes, input may be in any case.
//
// Bad arguments raise Lua errors. Parsing external strings (is_valid, version, parse) never raises.

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(UUID_HOST)
#include "host_sdk.h"
#else
#include <dmsdk/sdk.h>
#include <dmsdk/dlib/crypt.h>
#endif

#if defined(_WIN32)
#include <windows.h>
#include <bcrypt.h>
#pragma comment(lib, "bcrypt.lib")
#elif defined(__EMSCRIPTEN__)
// Emscripten's unistd.h declares it only with _GNU_SOURCE or _BSD_SOURCE
extern "C" int getentropy(void* buffer, size_t length);
#elif defined(__APPLE__) || defined(__ANDROID__)
// arc4random_buf is in stdlib.h
#elif defined(__linux__)
#include <errno.h>
#include <fcntl.h>
#include <sys/syscall.h>
#include <unistd.h>
#endif

namespace
{

const int UUID_BYTES = 16;
const int UUID_CHARS = 36;
const int SHA1_SIZE = 20;
// v5 joins the namespace and the name on the stack up to this size
const size_t V5_STACK_SIZE = 256;

const char NAMESPACE_DNS[] = "6ba7b810-9dad-11d1-80b4-00c04fd430c8";
const char NAMESPACE_URL[] = "6ba7b811-9dad-11d1-80b4-00c04fd430c8";
const char NAMESPACE_OID[] = "6ba7b812-9dad-11d1-80b4-00c04fd430c8";
const char NAMESPACE_X500[] = "6ba7b814-9dad-11d1-80b4-00c04fd430c8";
const char NIL_STRING[] = "00000000-0000-0000-0000-000000000000";
const char MAX_STRING[] = "ffffffff-ffff-ffff-ffff-ffffffffffff";

// Random source

#if defined(_WIN32)

bool FillRandom(uint8_t* buffer, size_t size)
{
    return BCRYPT_SUCCESS(BCryptGenRandom(NULL, buffer, (ULONG)size, BCRYPT_USE_SYSTEM_PREFERRED_RNG));
}

#elif defined(__EMSCRIPTEN__)

// crypto.getRandomValues; getentropy takes at most 256 bytes per call
bool FillRandom(uint8_t* buffer, size_t size)
{
    while (size > 0)
    {
        size_t chunk = size < 256 ? size : 256;
        if (getentropy(buffer, chunk) != 0)
            return false;
        buffer += chunk;
        size -= chunk;
    }
    return true;
}

#elif defined(__APPLE__) || defined(__ANDROID__)

// ChaCha20 seeded by the kernel; getrandom exists on Android only since API 28
bool FillRandom(uint8_t* buffer, size_t size)
{
    arc4random_buf(buffer, size);
    return true;
}

#elif defined(__linux__)

bool ReadUrandom(uint8_t* buffer, size_t size)
{
    int fd;
    do
    {
        fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
    } while (fd < 0 && errno == EINTR);
    if (fd < 0)
        return false;
    while (size > 0)
    {
        ssize_t n = read(fd, buffer, size);
        if (n < 0 && errno == EINTR)
            continue;
        if (n <= 0)
            break;
        buffer += n;
        size -= (size_t)n;
    }
    close(fd);
    return size == 0;
}

// getrandom through syscall to not depend on the glibc version; /dev/urandom on kernels before 3.17
// (ENOSYS) and in sandboxes whose seccomp filter doesn't know getrandom (EPERM)
bool FillRandom(uint8_t* buffer, size_t size)
{
#if defined(SYS_getrandom)
    while (size > 0)
    {
        long n = syscall(SYS_getrandom, buffer, size, 0);
        if (n < 0 && errno == EINTR)
            continue;
        if (n < 0 && (errno == ENOSYS || errno == EPERM))
            return ReadUrandom(buffer, size);
        if (n <= 0)
            return false;
        buffer += n;
        size -= (size_t)n;
    }
    return true;
#else
    return ReadUrandom(buffer, size);
#endif
}

#else

// Platform without a known source (consoles): v4 raises an error, the rest works
bool FillRandom(uint8_t* buffer, size_t size)
{
    (void)buffer;
    (void)size;
    return false;
}

#endif

// Bytes and strings

// Version is the high nibble of byte 6, the RFC variant (10xx) is the top bits of byte 8
void SetVersion(uint8_t* uuid, int version)
{
    uuid[6] = (uint8_t)((uuid[6] & 0x0F) | (version << 4));
    uuid[8] = (uint8_t)((uuid[8] & 0x3F) | 0x80);
}

int HexValue(char c)
{
    if (c >= '0' && c <= '9')
        return c - '0';
    if (c >= 'a' && c <= 'f')
        return c - 'a' + 10;
    if (c >= 'A' && c <= 'F')
        return c - 'A' + 10;
    return -1;
}

// Canonical string (8-4-4-4-12, hex in any case) to 16 bytes
bool Parse(const char* s, size_t length, uint8_t* uuid)
{
    if (length != UUID_CHARS)
        return false;
    int n = 0;
    for (int i = 0; i < UUID_CHARS;)
    {
        if (i == 8 || i == 13 || i == 18 || i == 23)
        {
            if (s[i] != '-')
                return false;
            ++i;
            continue;
        }
        int high = HexValue(s[i]);
        int low = HexValue(s[i + 1]);
        if (high < 0 || low < 0)
            return false;
        uuid[n++] = (uint8_t)(high << 4 | low);
        i += 2;
    }
    return true;
}

void PushUuid(lua_State* L, const uint8_t* uuid)
{
    static const char HEX[] = "0123456789abcdef";
    char out[UUID_CHARS];
    int n = 0;
    for (int i = 0; i < UUID_BYTES; ++i)
    {
        if (i == 4 || i == 6 || i == 8 || i == 10)
            out[n++] = '-';
        out[n++] = HEX[uuid[i] >> 4];
        out[n++] = HEX[uuid[i] & 0x0F];
    }
    lua_pushlstring(L, out, UUID_CHARS);
}

// String argument. Numbers are not converted: Lua keeps 14 digits, so different ids would become
// the same string. The error names the function itself: on a tail call LuaJIT doesn't know the
// name and prints '?'
const char* CheckString(lua_State* L, int index, size_t* length, const char* function, const char* argument)
{
    int type = lua_type(L, index);
    if (type != LUA_TSTRING)
        luaL_error(L, "uuid.%s: %s must be a string, got %s", function, argument, lua_typename(L, type));
    return lua_tolstring(L, index, length);
}

// External value: false if it is not a string or not a UUID
bool ToUuid(lua_State* L, int index, uint8_t* uuid)
{
    if (lua_type(L, index) != LUA_TSTRING)
        return false;
    size_t length;
    const char* s = lua_tolstring(L, index, &length);
    return Parse(s, length, uuid);
}

// Module functions

int V4(lua_State* L)
{
    uint8_t uuid[UUID_BYTES];
    if (!FillRandom(uuid, sizeof(uuid)))
        return luaL_error(L, "uuid.v4: system random source failed");
    SetVersion(uuid, 4);
    PushUuid(L, uuid);
    return 1;
}

int V5(lua_State* L)
{
    size_t ns_length;
    const char* ns_string = CheckString(L, 1, &ns_length, "v5", "namespace");
    uint8_t ns[UUID_BYTES];
    if (!Parse(ns_string, ns_length, ns))
        return luaL_error(L, "uuid.v5: namespace must be a uuid string (xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx)");
    size_t length;
    const char* name = CheckString(L, 2, &length, "v5", "name");
    if ((uint64_t)length > UINT32_MAX - UUID_BYTES)
        return luaL_error(L, "uuid.v5: name is too long");

    // HashSha1 has no streaming mode: the namespace and the name go in one buffer
    size_t size = UUID_BYTES + length;
    uint8_t stack[V5_STACK_SIZE];
    uint8_t* data = size <= sizeof(stack) ? stack : (uint8_t*)malloc(size);
    if (!data)
        return luaL_error(L, "uuid.v5: out of memory");
    memcpy(data, ns, UUID_BYTES);
    memcpy(data + UUID_BYTES, name, length);

    uint8_t digest[SHA1_SIZE];
    dmCrypt::HashSha1(data, (uint32_t)size, digest);
    if (data != stack)
        free(data);

    SetVersion(digest, 5);
    PushUuid(L, digest);
    return 1;
}

int IsValid(lua_State* L)
{
    uint8_t uuid[UUID_BYTES];
    lua_pushboolean(L, ToUuid(L, 1, uuid));
    return 1;
}

// Version number if the variant is RFC 9562, like uuid.UUID.version in Python; nil otherwise
int Version(lua_State* L)
{
    uint8_t uuid[UUID_BYTES];
    if (!ToUuid(L, 1, uuid) || (uuid[8] & 0xC0) != 0x80)
    {
        lua_pushnil(L);
        return 1;
    }
    lua_pushinteger(L, uuid[6] >> 4);
    return 1;
}

int ParseUuid(lua_State* L)
{
    uint8_t uuid[UUID_BYTES];
    if (!ToUuid(L, 1, uuid))
    {
        lua_pushnil(L);
        lua_pushstring(L, "not a uuid string");
        return 2;
    }
    lua_pushlstring(L, (const char*)uuid, UUID_BYTES);
    return 1;
}

int Format(lua_State* L)
{
    size_t length;
    const char* bytes = CheckString(L, 1, &length, "format", "bytes");
    if (length != UUID_BYTES)
        return luaL_error(L, "uuid.format: 16 bytes expected, got %d", (int)length);
    PushUuid(L, (const uint8_t*)bytes);
    return 1;
}

const luaL_Reg FUNCTIONS[] = {
    {"v4", V4},
    {"v5", V5},
    {"is_valid", IsValid},
    {"version", Version},
    {"parse", ParseUuid},
    {"format", Format},
    {0, 0}};

void SetString(lua_State* L, const char* key, const char* value)
{
    lua_pushstring(L, value);
    lua_setfield(L, -2, key);
}

// Pushes the module table and sets the global uuid
void Register(lua_State* L)
{
    luaL_register(L, "uuid", FUNCTIONS);
    SetString(L, "NAMESPACE_DNS", NAMESPACE_DNS);
    SetString(L, "NAMESPACE_URL", NAMESPACE_URL);
    SetString(L, "NAMESPACE_OID", NAMESPACE_OID);
    SetString(L, "NAMESPACE_X500", NAMESPACE_X500);
    SetString(L, "NIL", NIL_STRING);
    SetString(L, "MAX", MAX_STRING);
}

} // namespace

#if defined(UUID_HOST)

extern "C" int luaopen_uuid(lua_State* L)
{
    Register(L);
    return 1;
}

#else

static dmExtension::Result UuidInitialize(dmExtension::Params* params)
{
    Register(params->m_L);
    lua_pop(params->m_L, 1);
    return dmExtension::RESULT_OK;
}

// The symbol must match name in ext.manifest
DM_DECLARE_EXTENSION(Uuid, "Uuid", 0, 0, UuidInitialize, 0, 0, 0)

#endif
