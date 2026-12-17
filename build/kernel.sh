#!/bin/bash
# Build a kernel tree, its modules and its selftests.
#
#   kernel.sh <kernel tree> <config> <output directory> <selftest targets>
#
# This mirrors mkosi-kernel's kernel profile: the config is expanded with
# alldefconfig, the modules are installed under modules/<release> and the
# selftests are installed with KSFT_INSTALL_PATH. The objects go to $TMPDIR,
# which the box backs with Buck's on-disk scratch directory.
set -euo pipefail

src=$(realpath "$1")
config=$(realpath "$2")
out=$(realpath -m "$3")
targets=$4

if [[ ! -f "$src/Makefile" ]]; then
    echo "kernel-build: no kernel tree in $1; mount one with 'tine mount add linux <checkout>'" >&2
    exit 1
fi

build=${TMPDIR:-/var/tmp}/kernel
mkdir -p "$build" "$out"

export KBUILD_BUILD_TIMESTAMP="Fri Jun  5 15:58:00 CEST 2015"
export KBUILD_BUILD_HOST=tine
export KBUILD_BUILD_USER=tine

kmake() {
    make -C "$src" O="$build" "$@"
}

# A job per CPU, but no more than one per 2 GiB of available memory: compiling
# with debug info takes a lot of it.
jobs=$(nproc)
mem_jobs=$(awk '/^MemAvailable:/ { print int($2 / 2097152) }' /proc/meminfo)
if (( mem_jobs < 1 )); then
    mem_jobs=1
fi
if (( jobs > mem_jobs )); then
    jobs=$mem_jobs
fi
echo "kernel-build: building with $jobs jobs"

kmake KCONFIG_ALLCONFIG="$config" alldefconfig
kmake -j "$jobs"
kmake headers
release=$(kmake -s kernelrelease)
echo "kernel-build: built $release"

kmake INSTALL_MOD_PATH="$build/modroot" INSTALL_MOD_STRIP=1 modules_install
mkdir -p "$out/modules"
cp -a "$build/modroot/lib/modules/$release" "$out/modules/"
# The build and source links point into this build's scratch space.
rm -f "$out/modules/$release/build" "$out/modules/$release/source"

case "$(uname -m)" in
    x86_64) cp "$build/arch/x86/boot/bzImage" "$out/bzImage" ;;
    *) echo "kernel-build: unsupported architecture $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p "$out/selftests"
if [[ -n "$targets" ]]; then
    make -C "$src/tools/testing/selftests" O="$build" -j "$jobs" \
        TARGETS="$targets" KSFT_INSTALL_PATH="$out/selftests" install
fi
