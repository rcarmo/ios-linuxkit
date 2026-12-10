#define _GNU_SOURCE
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <sys/uio.h>
#include <unistd.h>

// preadv2 and pwritev2 at offset -1 use the file's own position, and so work
// on a pipe. Raw syscalls, since musl turns these into readv and writev.
static long rw(long call, int fd, char *buf) {
    struct iovec iov = {buf, 4};
    return syscall(call, fd, &iov, 1L, -1L, -1L, 0L);
}

int main(void) {
    char out[] = "abcd", in[4] = "";
    int pipes[2];
    if (pipe(pipes) != 0)
        return 1;
    if (rw(SYS_pwritev2, pipes[1], out) != 4)
        return perror("pwritev2 pipe"), 2;
    if (rw(SYS_preadv2, pipes[0], in) != 4 || memcmp(in, out, 4) != 0)
        return perror("preadv2 pipe"), 3;

    FILE *file = tmpfile();
    if (file == NULL)
        return 4;
    int fd = fileno(file);
    if (rw(SYS_pwritev2, fd, out) != 4 || rw(SYS_pwritev2, fd, out) != 4)
        return perror("pwritev2 file"), 5;
    if (lseek(fd, 0, SEEK_CUR) != 8)
        return fprintf(stderr, "position not moved\n"), 6;
    puts("rw-current-position-ok");
    return 0;
}
