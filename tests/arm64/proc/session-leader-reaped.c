#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

// Reap a session's leader and then a job of its own process group, which was
// left holding the controlling terminal. Run as init, so the job comes here.
int main(void) {
    int ends[2];
    if (getpid() != 1 || pipe(ends) != 0)
        return 1;
    pid_t leader = fork();
    if (leader == 0) {
        int ptm = open("/dev/ptmx", O_RDWR | O_NOCTTY);
        if (ptm < 0 || grantpt(ptm) != 0 || unlockpt(ptm) != 0 || setsid() < 0)
            _exit(2);
        if (open(ptsname(ptm), O_RDWR) < 0)
            _exit(3);
        pid_t job = fork();
        if (job == 0) {
            signal(SIGHUP, SIG_IGN);
            char byte;
            close(ends[1]);
            _exit(read(ends[0], &byte, 1) == 0 ? 0 : 4);
        }
        _exit(job > 0 && setpgid(job, job) == 0 ? 0 : 5);
    }
    int status;
    if (waitpid(leader, &status, 0) != leader || status != 0)
        return fprintf(stderr, "leader: %#x\n", status), 2;
    close(ends[1]);
    if (wait(&status) < 0 || status != 0)
        return fprintf(stderr, "job: %#x\n", status), 3;
    puts("session-leader-reaped-ok");
    return 0;
}
