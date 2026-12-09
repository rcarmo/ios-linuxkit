// LDAPR/LDAPRB/LDAPRH (FEAT_LRCPC) load and zero-extend; neighbouring
// unallocated encodings with o3:opc=1100 raise SIGILL. Encodings are given
// with .inst so the fixture builds without -march=armv8.3-a.
#include <setjmp.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>

static sigjmp_buf jump;

static void on_sigill(int sig) {
    (void) sig;
    siglongjmp(jump, 1);
}

#define LDAPR(insn, out, addr) \
    __asm__ volatile("mov x1, %1\n\t.inst " #insn "\n\tmov %0, x2" \
                     : "=r"(out) : "r"(addr) : "x1", "x2", "memory")

int main(void) {
    static uint64_t word = 0x8899aabbccddeeffULL;
    uint64_t v;

    LDAPR(0x38bfc022, v, &word); // ldaprb w2, [x1]
    if (v != 0xff) return 10;
    LDAPR(0x78bfc022, v, &word); // ldaprh w2, [x1]
    if (v != 0xeeff) return 11;
    LDAPR(0xb8bfc022, v, &word); // ldapr w2, [x1]
    if (v != 0xccddeeff) return 12;
    LDAPR(0xf8bfc022, v, &word); // ldapr x2, [x1]
    if (v != word) return 13;

    // Rt == Rn: the loaded value replaces the address.
    __asm__ volatile("mov x1, %1\n\t.inst 0xf8bfc021\n\tmov %0, x1" // ldapr x1, [x1]
                     : "=r"(v) : "r"(&word) : "x1", "memory");
    if (v != word) return 14;

    signal(SIGILL, on_sigill);
    // A=0, then R=1, then Rs=0: unallocated, must not load.
    static const int reserved = 3;
    int faulted = 0;
    if (sigsetjmp(jump, 1) == 0) LDAPR(0xf83fc022, v, &word); else faulted++;
    if (sigsetjmp(jump, 1) == 0) LDAPR(0xf8ffc022, v, &word); else faulted++;
    if (sigsetjmp(jump, 1) == 0) LDAPR(0xf8a0c022, v, &word); else faulted++;
    if (faulted != reserved) return 20 + faulted;

    puts("ldapr-ok");
    return 0;
}
