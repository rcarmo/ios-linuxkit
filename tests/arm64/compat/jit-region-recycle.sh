#!/bin/sh
# The JIT's code region is recycled when full, and code runs right after.
#
# A 256 KB region (ISH_JIT_REGION_KB) and a hot threshold of 1 (ISH_JIT_HOT)
# make a short shell loop fill the region many times over. Every flush
# invalidates the blocks holding code while threads are between blocks; a
# block freed too early, or a stale link into a recycled region, shows up as
# a wrong checksum or a crash. ISH_JIT_STATS must report region flushes.
#
# Usage: jit-region-recycle.sh <ish binary> <fakefs rootfs>
set -u
ISH=$1
ROOTFS=$2
want=d29751f2649b32ff572b5e0a9f541ea660a50f94ff0beedfb0b692b924cc8025
out=$(ISH_JIT_STATS=1 ISH_JIT_REGION_KB=256 ISH_JIT_HOT=1 "$ISH" -f "$ROOTFS" /bin/sh -c '
    for i in $(seq 40); do
        sum=$(head -c 1000000 /dev/zero | sha256sum | cut -d" " -f1)
        [ "$sum" = '"$want"' ] || { echo "BAD $i $sum"; exit 1; }
        ls / >/dev/null
    done
    echo LOOP_OK' 2>&1)
if ! printf '%s\n' "$out" | grep -q 'JIT('; then
    echo "SKIP: not a JIT build"
    echo PASS
    exit 0
fi
if ! printf '%s\n' "$out" | grep -qx LOOP_OK; then
    printf '%s\n' "$out" | grep -v JIT | tail -5
    echo FAIL
    exit 1
fi
flushes=$(printf '%s\n' "$out" | sed -n 's/.*region flushes \([0-9]*\).*/\1/p' | tail -1)
if [ "${flushes:-0}" -lt 2 ]; then
    echo "FAIL the region was never recycled (flushes: ${flushes:-none})"
    exit 1
fi
echo "region flushes: $flushes"
echo PASS
