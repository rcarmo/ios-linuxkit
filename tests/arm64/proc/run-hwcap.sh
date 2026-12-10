#!/usr/bin/env bash
# AT_HWCAP stays FP|ASIMD (0x3) by default; ISH_HWCAP adds only AES, PMULL,
# SHA1, SHA2, CRC32 and ATOMICS (0x1f8).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CC="${CC:-clang}"
ISH_BIN="${ISH_BIN:-$PROJECT_DIR/build-arm64-linux/ish}"
ROOTFS="${ROOTFS:-$PROJECT_DIR/debian-arm64-fakefs}"
TIMEOUT_S="${TIMEOUT_S:-60}"
HOST_TMP="$(mktemp -d)"
trap 'rm -rf "$HOST_TMP"' EXIT

test -x "$ISH_BIN"
test -d "$ROOTFS"
"$CC" -O2 -static -Wall -Wextra -Werror "$SCRIPT_DIR/hwcap.c" -o "$HOST_TMP/hwcap"
tar -C "$HOST_TMP" -cf - hwcap |
    timeout "$TIMEOUT_S" "$ISH_BIN" -f "$ROOTFS" /bin/sh -c \
        'mkdir -p /tmp/arm64-hwcap && tar -xf - -C /tmp/arm64-hwcap'
check() {
    local expected=$1
    shift
    local out
    out="$(env "$@" timeout "$TIMEOUT_S" "$ISH_BIN" -f "$ROOTFS" /tmp/arm64-hwcap/hwcap | grep '^hwcap=')"
    test "$out" = "hwcap=$expected" || { echo "$*: $out, expected hwcap=$expected" >&2; exit 1; }
}
check 0x3 -u ISH_HWCAP
check 0x1fb ISH_HWCAP=0x1fb
check 0x1fb ISH_HWCAP=0xffffffff
check 0x3 ISH_HWCAP=0
echo 'hwcap-gate-ok'
