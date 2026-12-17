#!/bin/bash
set -euo pipefail

. /usr/lib/vfs-ci/vfs-ci-lib.sh

# VFS/filesystem selftest targets to run
TARGETS=(
	mount
	mount_setattr
	# filesystems
	filelock
	tmpfs
	pidfd
	pid_namespace
	cachestat
)

cd /usr/lib/kernel/selftests

ARGS=()

if [[ $# -gt 0 ]]; then
	for t in "$@"; do
		ARGS+=(-c "$t")
	done
else
	for t in "${TARGETS[@]}"; do
		ARGS+=(-c "$t")
	done
fi

for t in "${SELFTESTS_DENYLIST[@]}"; do
	ARGS+=(-S "$t")
done

# pidfd_test forks until it gets a recycled pid, which in the VMs of the CI
# can take longer than kselftest's default timeout of 45 seconds.
ARGS+=(--override-timeout 300)

exec > >(tee "$RESULTS/selftests.log") 2>&1
./run_kselftest.sh "${ARGS[@]}"
