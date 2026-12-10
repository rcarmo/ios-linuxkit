# ISH_HWCAP and OpenSSL SHA-256 — 2026-12-09

## Scope

OpenSSL 3 (Alpine 3.21 `openssl-libs-static`, linked static with musl) hashes 64 MiB with SHA-256 in the guest. The program is the `sha256-64m.c` listing below. Branch `opt-in-hwcap` on `d23ae89c`, plus the macOS SDK `posix_spawn` build fix, which the macOS CLI needs to compile.

## Host and measurement

- Apple M1 Mac, macOS 14 (Darwin 23.6.0), Xcode 16.2 (macOS 15.2 SDK).
- macOS CLI release build: `meson setup -Dguest_arch=arm64 -Djit=false -Djit_emit=false -Dcli_aot= -Dbuildtype=release`.
- Alpine 3.24.2 aarch64 minirootfs imported with `tools/fakefsify`.
- Three runs per row, one emulator per run, bash `time`. Other work ran on the Mac at the same time (load average 4 to 8), so the table gives user CPU seconds.

## Results

| Binary | Environment | User CPU (s) |
|---|---|---|
| `master` | none | 5.73, 5.11, 6.54 |
| `opt-in-hwcap` | none | 6.72, 6.00, 6.28 |
| `opt-in-hwcap` | `ISH_HWCAP=0x1fb` | 0.41, 0.40, 0.38 |

All nine runs print `281e519df3077b557c6b03f5da83c4e8d397219259615dd7c3308f89cae8f2a6`, as the program does natively in an AArch64 Linux container on the same Mac with and without `OPENSSL_armcap=0`. A second program that hashes the output of AES-256-GCM, AES-128-CBC, ChaCha20, SHA-1, SHA-256 and SHA-512 over 1 MiB printed the native value in the guest with and without `ISH_HWCAP=0x1fb`. CRC32 and LSE atomics were not timed.

## Program

```c
// SHA-256 of 64 MiB (bytes i & 0xff) through OpenSSL's EVP interface.
#include <openssl/evp.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    size_t n = 64u << 20;
    unsigned char *buf = malloc(n);
    if (buf == NULL)
        return 1;
    for (size_t i = 0; i < n; i++)
        buf[i] = (unsigned char) i;
    unsigned char md[32];
    unsigned int len = 0;
    if (!EVP_Digest(buf, n, md, &len, EVP_sha256(), NULL))
        return 2;
    for (unsigned int i = 0; i < len; i++)
        printf("%02x", md[i]);
    putchar('\n');
    return 0;
}
```

Build: `gcc -O2 -static sha256-64m.c -o sha256-64m -lcrypto` in an `alpine:3.21` linux/arm64 container.
