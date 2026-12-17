#!/bin/bash
# Build fstests and install it, with unionmount-testsuite, under var/lib/xfstests.
#
#   fstests.sh <output directory> <fstests tree> <unionmount-testsuite tree>
#
# fstests builds in its source tree, so the build runs on a copy of it in
# $TMPDIR, which the box backs with Buck's on-disk scratch directory.
set -euo pipefail

out=$(realpath -m "$1")
src=$(realpath "$2")
unionmount=$(realpath "$3")

build=${TMPDIR:-/var/tmp}/fstests
mkdir -p "$build" "$out"
cp -a "$src/." "$build/"
cd "$build"

jobs=$(nproc)
mem_jobs=$(awk '/^MemAvailable:/ { print int($2 / 2097152) }' /proc/meminfo)
if (( mem_jobs < 1 )); then
    mem_jobs=1
fi
if (( jobs > mem_jobs )); then
    jobs=$mem_jobs
fi

make -j "$jobs"
# Not DESTDIR: fstests' install-sh prepends it to PKG_LIB_DIR, which has it
# already. Everything in an image is owned by root anyway, so install as whoever
# runs the build rather than chown to root.
make install PKG_LIB_DIR="$out/var/lib/xfstests" PKG_USER="$(id -u)" PKG_GROUP="$(id -g)"

mkdir -p "$out/var/lib/xfstests/src"
cp -a "$unionmount/." "$out/var/lib/xfstests/src/unionmount-testsuite/"
