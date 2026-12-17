#!/bin/bash
# Add the users fstests runs tests as to the image mounted at /buildroot.
#
# They go into the image's own files rather than coming in as userdb
# credentials, so that they resolve without nss-systemd. tmpfiles creates
# their homes at boot.
set -euo pipefail

root=/buildroot

for entry in fsgqa:2000 fsgqa2:3000 123456-fsgqa:4000; do
    name=${entry%:*}
    id=${entry#*:}
    echo "$name:x:$id:$id::/home/$name:/bin/bash" >>"$root/etc/passwd"
    echo "$name:x:$id:" >>"$root/etc/group"
    echo "$name:!*:::::::" >>"$root/etc/shadow"
    if [[ -e "$root/etc/gshadow" ]]; then
        echo "$name:!::" >>"$root/etc/gshadow"
    fi
done
