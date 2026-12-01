// Regression: clone3 ignores clone_args.pidfd unless CLONE_PIDFD is set, as
// Linux does. glibc's pthread_create fills pidfd on every clone3 call, so
// refusing any non-zero pidfd failed every glibc thread with EINVAL (the
// official Dart SDK: "Could not start thread dart:io EventHandler: 22").
//
// Usage: clone3-pidfd
// Prints "PASS" or "FAIL ...". Exit status 0 on pass.
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef SYS_clone3
#define SYS_clone3 435
#endif

struct clone_args_v0 {
    uint64_t flags, pidfd, child_tid, parent_tid, exit_signal, stack, stack_size, tls;
};

int main(void) {
    int unused_pidfd = -1;
    struct clone_args_v0 args;
    memset(&args, 0, sizeof(args));
    args.pidfd = (uint64_t) (uintptr_t) &unused_pidfd;
    args.exit_signal = SIGCHLD;

    long child = syscall(SYS_clone3, &args, sizeof(args));
    if (child == 0)
        _exit(7);
    if (child < 0) {
        printf("FAIL clone3 with pidfd set and no CLONE_PIDFD: errno %d\n", errno);
        return 1;
    }

    int status = 0;
    if (waitpid((pid_t) child, &status, 0) != child || !WIFEXITED(status) || WEXITSTATUS(status) != 7) {
        printf("FAIL the clone3 child did not exit as expected (status %d)\n", status);
        return 1;
    }
    printf("PASS\n");
    return 0;
}
