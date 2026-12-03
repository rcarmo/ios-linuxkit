#!/usr/bin/env bash
# Linux-compatibility regressions: each *.c here is a guest program that
# prints PASS as its last line (exit 0) when the engine answers as Linux
# does; each *.sh drives the ish binary from the host.
#
# On an AArch64 Linux host every test is built static with $CC and first run
# natively, as the oracle. Elsewhere (a Mac), GUEST_BUILD=1 builds them in
# the guest with its own gcc (apk add build-base) and skips the oracle.
#
# Usage: ISH_BIN=... ROOTFS=... tests/arm64/compat/run.sh [name...]
set -euo pipefail
shopt -s nullglob
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="$(cd "$HERE/../../.." && pwd)"
CC="${CC:-clang}"
ISH_BIN="${ISH_BIN:-$PROJECT/build-arm64-linux/ish}"
ROOTFS="${ROOTFS:-$PROJECT/debian-arm64-fakefs}"
TIMEOUT_S="${TIMEOUT_S:-120}"
GUEST_BUILD="${GUEST_BUILD:-0}"
GUEST_WORK=/tmp/arm64-compat
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
test -x "$ISH_BIN" || { echo "missing ish binary: $ISH_BIN" >&2; exit 1; }
test -d "$ROOTFS" || { echo "missing rootfs: $ROOTFS" >&2; exit 1; }

names=("$@")
if [ ${#names[@]} = 0 ]; then
    for source in "$HERE"/*.c "$HERE"/*.sh; do
        name="$(basename "$source")"
        [ "$name" = run.sh ] || names+=("$name")
    done
fi
programs=()
for name in "${names[@]}"; do
    case "$name" in *.c) programs+=("${name%.c}");; esac
done

if [ ${#programs[@]} = 0 ]; then
    :
elif [ "$GUEST_BUILD" = 1 ]; then
    for program in "${programs[@]}"; do cp "$HERE/$program.c" "$TMP/"; done
    tar -C "$TMP" -cf - . | timeout "$TIMEOUT_S" "$ISH_BIN" -f "$ROOTFS" /bin/sh -c "
        rm -rf $GUEST_WORK && mkdir -p $GUEST_WORK && tar -xf - -C $GUEST_WORK && cd $GUEST_WORK &&
        for p in ${programs[*]}; do gcc -static -O0 -w -pthread -o \$p \$p.c -lrt || exit 1; done"
else
    test "$(uname -m)" = aarch64 || { echo 'native AArch64 oracle required (or GUEST_BUILD=1)' >&2; exit 1; }
    for program in "${programs[@]}"; do
        "$CC" -O0 -static -Wall -Wextra -pthread "$HERE/$program.c" -o "$TMP/$program" -lrt
        timeout "$TIMEOUT_S" "$TMP/$program" | tail -1 | grep -qx PASS ||
            { echo "$program: the native oracle failed" >&2; exit 1; }
    done
    tar -C "$TMP" -cf - "${programs[@]}" | timeout "$TIMEOUT_S" "$ISH_BIN" -f "$ROOTFS" /bin/sh -c \
        "rm -rf $GUEST_WORK && mkdir -p $GUEST_WORK && tar -xf - -C $GUEST_WORK"
fi

failed=0
for name in "${names[@]}"; do
    case "$name" in
        *.c) out="$(timeout "$TIMEOUT_S" "$ISH_BIN" -f "$ROOTFS" "$GUEST_WORK/${name%.c}" 2>&1)" || true ;;
        *.sh) out="$(timeout "$TIMEOUT_S" bash "$HERE/$name" "$ISH_BIN" "$ROOTFS" 2>&1)" || true ;;
    esac
    if printf '%s\n' "$out" | grep -qx PASS; then
        echo "ok   ${name%.*}"
    else
        echo "FAIL ${name%.*}"
        printf '%s\n' "$out" | grep -v '^ok ' | tail -8 | sed 's/^/     /'
        failed=1
    fi
done
[ "$failed" = 0 ] && echo 'arm64-compat-ok'
exit "$failed"
