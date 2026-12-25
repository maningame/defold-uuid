// Broken system random source for test/faults.lua, loaded with LD_PRELOAD. uuid.cpp stays as is:
// it reaches the source through syscall, open and read, and these are replaced here.
//
// Bytes are predictable, so the test sees which source filled every byte of the id:
// getrandom gives 01 02 03 …, /dev/urandom gives 81 82 83 …
//
//   FAULT_GETRANDOM  ok | short | eintr | enosys | eperm | eio | zero
//   FAULT_URANDOM    ok | short | eintr | eacces | eio | eof

#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

static int urandom_fd = -1;
static unsigned calls; // eintr fails every call but each third one

static int mode(const char* variable, const char* value)
{
    const char* s = getenv(variable);
    return strcmp(s ? s : "ok", value) == 0;
}

static long fail(int error)
{
    errno = error;
    return -1;
}

static long fill(unsigned char* buffer, size_t size, unsigned char first, int is_short)
{
    static unsigned char n;
    static size_t left;
    if (left == 0)
    {
        n = first;
        left = 16; // one id
    }
    if (is_short && size > 5)
        size = 5;
    for (size_t i = 0; i < size; ++i)
        buffer[i] = n++;
    left -= size;
    return (long)size;
}

long syscall(long number, ...)
{
    va_list args;
    va_start(args, number);
    long a[6];
    for (int i = 0; i < 6; ++i)
        a[i] = va_arg(args, long);
    va_end(args);

    if (number != SYS_getrandom)
    {
        long (*real)(long, ...) = (long (*)(long, ...))dlsym(RTLD_NEXT, "syscall");
        return real(number, a[0], a[1], a[2], a[3], a[4], a[5]);
    }
    if (mode("FAULT_GETRANDOM", "enosys"))
        return fail(ENOSYS);
    if (mode("FAULT_GETRANDOM", "eperm"))
        return fail(EPERM);
    if (mode("FAULT_GETRANDOM", "eio"))
        return fail(EIO);
    if (mode("FAULT_GETRANDOM", "zero"))
        return 0;
    if (mode("FAULT_GETRANDOM", "eintr") && ++calls % 3 != 0)
        return fail(EINTR);
    return fill((unsigned char*)a[0], (size_t)a[1], 0x01, mode("FAULT_GETRANDOM", "short"));
}

int open(const char* path, int flags, ...)
{
    va_list args;
    va_start(args, flags);
    int permissions = (flags & O_CREAT) ? va_arg(args, int) : 0;
    va_end(args);

    int is_urandom = strcmp(path, "/dev/urandom") == 0;
    if (is_urandom && mode("FAULT_URANDOM", "eacces"))
        return (int)fail(EACCES);
    if (is_urandom && mode("FAULT_URANDOM", "eintr") && ++calls % 3 != 0)
        return (int)fail(EINTR);
    int (*real)(const char*, int, ...) = (int (*)(const char*, int, ...))dlsym(RTLD_NEXT, "open");
    int fd = real(path, flags, permissions);
    if (is_urandom)
        urandom_fd = fd;
    return fd;
}

ssize_t read(int fd, void* buffer, size_t size)
{
    if (fd < 0 || fd != urandom_fd)
    {
        ssize_t (*real)(int, void*, size_t) = (ssize_t (*)(int, void*, size_t))dlsym(RTLD_NEXT, "read");
        return real(fd, buffer, size);
    }
    if (mode("FAULT_URANDOM", "eio"))
        return fail(EIO);
    if (mode("FAULT_URANDOM", "eof"))
        return 0;
    if (mode("FAULT_URANDOM", "eintr") && ++calls % 3 != 0)
        return fail(EINTR);
    return fill((unsigned char*)buffer, size, 0x81, mode("FAULT_URANDOM", "short"));
}
