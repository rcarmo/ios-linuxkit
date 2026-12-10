#!/usr/bin/env bash
set -euo pipefail
PROJECT=$(cd "$(dirname "$0")/../../.." && pwd)
ISH_BIN=${ISH_BIN:-$PROJECT/build-arm64-linux/ish}
ROOTFS=${ROOTFS:-$PROJECT/alpine-arm64-fakefs}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/dir"
echo kept > "$TMP/file"

timeout -k 3 30 "$ISH_BIN" -f "$ROOTFS" /bin/sh -ec '
    mkdir -p /tmp/readonly-mount
    mount -t real -o ro "$1" /tmp/readonly-mount
    cd /tmp/readonly-mount
    refused() {
        if "$@" 2> /tmp/readonly-error; then echo "not refused: $*"; exit 1; fi
        grep -q "Read-only file system" /tmp/readonly-error || { cat /tmp/readonly-error; exit 1; }
    }
    refused touch new
    refused touch file
    refused cp /etc/passwd file
    refused rm file
    refused mv file moved
    refused ln file link
    refused ln -s file link
    refused mkdir made
    refused rmdir dir
    refused mkfifo fifo
    refused chmod 777 file
    test "$(cat file)" = kept
    echo readonly-mount-ok
' sh "$TMP" | tee "$TMP/log"
grep -qx readonly-mount-ok "$TMP/log"
