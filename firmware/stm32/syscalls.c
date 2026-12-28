/* The C library expects these for files. The cube has none, so they all say no. */
#include <errno.h>

int _close(int file) { (void)file; errno = EBADF; return -1; }
int _lseek(int file, int offset, int from) { (void)file; (void)offset; (void)from; errno = EBADF; return -1; }
int _read(int file, char *data, int count) { (void)file; (void)data; (void)count; errno = EBADF; return -1; }
int _write(int file, char *data, int count) { (void)file; (void)data; (void)count; errno = EBADF; return -1; }
