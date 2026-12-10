#!/usr/bin/env bash
set -euo pipefail
PROJECT=$(cd "$(dirname "$0")/../../.." && pwd)
ISH_BIN=${ISH_BIN:-$PROJECT/build-arm64-linux/ish}
ROOTFS=${ROOTFS:-$PROJECT/alpine-arm64-fakefs}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/outer/inner" "$TMP/inner"
echo outer > "$TMP/outer/file"
echo inner > "$TMP/inner/file"

# The redirects keep every open in the one shell, so a lookup can meet what the
# lookup before it left behind.
timeout -k 3 20 "$ISH_BIN" -f "$ROOTFS" /bin/sh -ec '
    mkdir -p /tmp/nested-mount
    mount -t real "$1/outer" /tmp/nested-mount
    mount -t real "$1/inner" /tmp/nested-mount/inner
    read -r a < /tmp/nested-mount/file
    read -r b < /tmp/nested-mount/inner/file
    test "$a $b" = "outer inner"
    echo nested-mount-ok
' sh "$TMP" | grep -x nested-mount-ok
