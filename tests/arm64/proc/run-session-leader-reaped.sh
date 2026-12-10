#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
PROJECT=$(cd "$HERE/../../.." && pwd)
ISH_BIN=${ISH_BIN:-$PROJECT/build-arm64-linux/ish}
ROOTFS=${ROOTFS:-$PROJECT/alpine-arm64-fakefs}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
"${CC:-clang}" -O2 -static -Wall -Wextra -Werror "$HERE/session-leader-reaped.c" -o "$TMP/session-leader-reaped"
tar -C "$TMP" -cf - session-leader-reaped | timeout -k 3 20 "$ISH_BIN" -f "$ROOTFS" /bin/tar -xf - -C /tmp
timeout -k 3 20 "$ISH_BIN" -f "$ROOTFS" /tmp/session-leader-reaped
