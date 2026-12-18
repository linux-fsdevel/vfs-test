#!/bin/bash
# Shared preamble for vfs-ci test runner scripts.

# Detect distro — gives us $ID ("fedora", "debian", …), $VERSION_ID, etc.
. /etc/os-release

echo "vfsci: running on ${ID} ${VERSION_ID:-unstable} ($(uname -r))"

busctl call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager SetShowStatus s no || true

# Where the runs leave their logs and results. The CI binds a directory of the
# host here, so that they outlive the VM.
RESULTS=/var/lib/vfs-ci/results
mkdir -p "$RESULTS"

save_kernel_log() {
	journalctl -k -b --no-pager >"$RESULTS/kernel.log" 2>&1 || true
}
trap save_kernel_log EXIT

# Known-flaky or expected-failing tests per suite.
XFS_EXCLUDE=""
OVL_EXCLUDE=""
SELFTESTS_DENYLIST=(filesystems:file_stressor filelock:ofdlocks)

case "$ID" in
    debian)
	    # Quota tools on Debian are too old. We need >=4.11
	    XFS_EXCLUDE+="-x quota"
	    OVL_EXCLUDE+="-x quota"
	    # Quota-related tests not in the quota group; fail with quota-tools <4.11
	    XFS_EXCLUDE+=" -e generic/305 -e generic/326 -e generic/327 -e generic/328 -e xfs/213 -e xfs/214"
        ;;
    fedora)
        ;;
esac

# xfs/008: unreliable - "holes has value of 44 holes is NOT in range 45 .. 55"
# xfs/059, xfs/060: flaky under CI load - slow/timing-sensitive tests that
# fail intermittently (~1-2% of runs); kdevops lists both in over-10s.txt.
# xfs/841: deterministic failure since it landed upstream - the reproducible
# image test reports "Filesystem images differ" in this build environment.
XFS_EXCLUDE+=" -e xfs/008 \
 -e xfs/017 \
 -e xfs/018 \
 -e xfs/059 \
 -e xfs/060 \
 -e xfs/176 \
 -e xfs/556 \
 -e xfs/620 \
 -e xfs/841"
OVL_EXCLUDE+=" -e generic/091 \
 -e generic/103 \
 -e generic/263 \
 -e generic/760 \
 ${XFS_EXCLUDE}"

# Tests that fail on mainline (v7.4-rc7). They still run, but a run in which
# nothing else fails passes, so that a failed run means something new broke.
XFS_KNOWN_FAILURES=(
	# Stale data past EOF after an append write, shutdown and remount.
	generic/794
	# cp prints an extra "cannot remove" error that the expected output lacks.
	xfs/320
)
OVL_KNOWN_FAILURES=(
	# cachestat() reports no cached pages on overlayfs.
	generic/798
	# Reading a file whose lowerdata was removed doesn't fail with ENOENT.
	overlay/079
	overlay/085
	overlay/088
)

# Returns the exit status of ./check, given as first argument, unless all
# tests that failed are known failures, given after it.
fstests_status() {
	local rc=$1 log="$RESULTS/fstests/check.log" t
	local -a lines=() failures=() unexpected=()
	shift

	if [ "$rc" -eq 0 ]; then
		return 0
	fi

	# When ./check got through all tests its log ends with the failures and
	# their number. Anything else failed in some other way.
	mapfile -t lines < <(tail -n 2 "$log")
	if [ "${#lines[@]}" -ne 2 ] ||
	   [[ "${lines[0]}" != "Failures: "* ]] ||
	   [[ ! "${lines[1]}" =~ ^Failed\ [0-9]+\ of\ [0-9]+\ tests$ ]] ||
	   grep -qx 'Interrupted!' "$log"; then
		return "$rc"
	fi

	read -r -a failures <<<"${lines[0]#Failures: }"
	for t in "${failures[@]}"; do
		if [[ " $* " != *" $t "* ]]; then
			unexpected+=("$t")
		fi
	done

	if [ "${#unexpected[@]}" -ne 0 ]; then
		echo "vfsci: unexpected failures: ${unexpected[*]}"
		return "$rc"
	fi

	echo "vfsci: all failures are known: ${failures[*]}"
}
