#!/bin/bash
# Fail if a program under one of the given directories of the image misses a
# shared library, rather than having every test that runs it fail in the VM.
#
# Runs chrooted into the image.
set -uo pipefail

status=0
for dir in "$@"; do
    [[ -d "$dir" ]] || continue
    while IFS= read -r -d '' program; do
        out=$(ldd "$program" 2>/dev/null) || continue
        if grep -q 'not found' <<<"$out"; then
            echo "check-libs: $program: $(grep 'not found' <<<"$out" | tr -s '\t\n' ' ')" >&2
            status=1
        fi
    done < <(find "$dir" -type f -perm -u+x -print0)
done
exit $status
