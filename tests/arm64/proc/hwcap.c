// Print AT_HWCAP; run-hwcap.sh compares it with the ISH_HWCAP it set.
#include <stdio.h>
#include <sys/auxv.h>

int main(void) {
    printf("hwcap=%#lx\n", getauxval(AT_HWCAP));
    return 0;
}
