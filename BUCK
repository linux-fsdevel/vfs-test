load("@tine//box:defs.bzl", "box")
load("@tine//distribution:defs.bzl", "distribution")
load("@tine//git:defs.bzl", "git")
load("@tine//image:defs.bzl", "image")
load(":rules.bzl", "box_build", "kernel", "tree")

# The kernel tree under test. It is empty in the repository, mount a checkout over it:
#
#     tine/bin/tine mount add linux <kernel checkout>
git.checkout(name = "linux")

git.fetch(
    name = "xfstests.git",
    repo = "https://github.com/kdave/xfstests.git",
    rev = "71641219a506ac62bfa231592394265ca812670e",
)

git.fetch(
    name = "unionmount-testsuite.git",
    repo = "https://github.com/amir73il/unionmount-testsuite.git",
    rev = "f48a57d2a7db5f86ff3dbc4444c3c3041e182d7d",
)

# Builds the kernel and its selftests. It follows the distribution of the image, so the selftests
# link against the libraries the image ships.
box.new(
    name = "kernel-build.box",
    packages = distribution.packages(
        [
            "bash",
            "bc",
            "binutils",
            "bison",
            "coreutils",
            "cpio",
            "diffutils",
            "dwarves",
            "findutils",
            "flex",
            "gawk",
            "gcc",
            "grep",
            "gzip",
            "hostname",
            "kmod",
            "make",
            "openssl",
            "perl",
            "python3",
            "python3-docutils",
            "rsync",
            "sed",
            "tar",
            "zstd",
        ],
        {
            "debian": [
                "git",
                "libasound2-dev",
                "libc6-dev",
                "libcap-dev",
                "libcap-ng-dev",
                "libelf-dev",
                "libfuse3-dev",
                "libmnl-dev",
                "libnuma-dev",
                "libpopt-dev",
                "libssl-dev",
                "liburing-dev",
                "xz-utils",
            ],
            "fedora": [
                "alsa-lib-devel",
                "elfutils-libelf-devel",
                "fuse-devel",
                "git-core",
                "glibc-static",
                "libcap-devel",
                "libcap-ng-devel",
                "libcap-static",
                "libmnl-devel",
                "liburing-devel",
                "numactl-devel",
                "openssl-devel",
                "popt-devel",
                "which",
                "xz",
            ],
        },
    ),
    release = distribution.release_target("release"),
)

# Builds fstests: the libraries its configure looks for. It takes the packages of the kernel build
# box, but resolves them together with its own, which can pick other packages than that box got, so
# it is not a layer over it.
box.new(
    name = "fstests-build.box",
    parent = ":kernel-build.box",
    layered = False,
    packages = distribution.packages(
        [
            "autoconf",
            "automake",
            "libtool",
            "pkgconf",
        ],
        {
            "debian": [
                "libacl1-dev",
                "libaio-dev",
                "libattr1-dev",
                "libbtrfs-dev",
                "libbtrfsutil-dev",
                "libgdbm-dev",
                "uuid-dev",
                "xfslibs-dev",
            ],
            "fedora": [
                "btrfs-progs-devel",
                "gdbm-devel",
                "libacl-devel",
                "libaio-devel",
                "libattr-devel",
                "libuuid-devel",
                "xfsprogs-devel",
            ],
        },
    ),
    release = distribution.release_target("release"),
)

SELFTESTS = [
    "cachestat",
    "filelock",
    "mount",
    "mount_setattr",
    "pid_namespace",
    "pidfd",
    "tmpfs",
]

kernel(
    name = "kernel",
    box = ":kernel-build.box",
    config = "ci/mkosi/mkosi.kernel.config",
    script = "build/kernel.sh",
    selftests = SELFTESTS,
    src = ":linux",
)

box_build(
    name = "fstests",
    box = ":fstests-build.box",
    script = "build/fstests.sh",
    args = [
        "$(location :xfstests.git)",
        "$(location :unionmount-testsuite.git)",
    ],
)

# The units and scripts that run the test suites in the guest, and the rest of its configuration.
tree(
    name = "guest",
    src = "ci/mkosi/mkosi.extra",
)

# What every test run needs in the guest.
PACKAGES = distribution.packages(
    [
        "acl",
        "attr",
        "bash",
        "bc",
        "coreutils",
        "cpio",
        "diffutils",
        "e2fsprogs",
        "file",
        "findutils",
        "gawk",
        "grep",
        "gzip",
        "jq",
        "kmod",
        "less",
        "psmisc",
        "python3",
        "sed",
        "socat",
        "strace",
        "sudo",
        "systemd",
        "util-linux",
        "zstd",
    ],
    {
        "debian": [
            "iproute2",
            "libcap-ng0",
            "libcap2",
            "libmnl0",
            "libnuma1",
            "libpopt0",
            "liburing2",
            # mount and umount, which Debian doesn't ship with util-linux.
            "mount",
            "procps",
            # /sbin/init, which plain systemd doesn't ship on Debian.
            "systemd-sysv",
            "udev",
        ],
        "fedora": [
            "iproute",
            "libcap",
            "libcap-ng",
            "libmnl",
            "liburing",
            "numactl-libs",
            "popt",
            "procps-ng",
            "systemd-udev",
        ],
    },
)

# What fstests needs in the guest, after mkosi-kernel's fstests profile.
FSTESTS_PACKAGES = distribution.packages(
    [
        "blktrace",
        "btrfs-progs",
        "dbench",
        "dosfstools",
        "dump",
        "exfatprogs",
        "f2fs-tools",
        "fio",
        "fuse3",
        "hostname",
        "lvm2",
        "mtools",
        "nvme-cli",
        "quota",
        "udftools",
        "xfsdump",
        "xfsprogs",
    ],
    {
        "debian": [
            "fdisk",
            "fsverity",
            "libaio1t64",
            "libbtrfsutil1t64",
            "libgdbm6t64",
            "libhwloc15",
            "perl",
            "sqlite3",
        ],
        "fedora": [
            "fio-engine-libaio",
            "fsverity-utils",
            "gdbm",
            "hwloc-libs",
            "libaio",
            "libbtrfsutil",
            # Not perl, whose whole module collection doesn't install in an image.
            "perl-interpreter",
            "sqlite",
            "xfsprogs-xfs_scrub",
        ],
    },
)

# What the test suites need of a distribution. It doesn't depend on the kernel under test, so a build
# for another kernel starts from it.
image.layer(
    name = "base",
    packages = PACKAGES,
    ops = [
        image.ops.run(["cp", "-rT", "--preserve=mode", "$(location :guest)", "/buildroot"]),
        image.ops.hwdb(),
    ],
)

# What fstests needs on top. The users fstests runs tests as are in the image's own files, so that
# they resolve without nss-systemd, and tmpfiles creates their homes at boot.
image.layer(
    name = "fstests-base",
    parent = ":base",
    packages = FSTESTS_PACKAGES,
    ops = [
        image.ops.copy(":fstests", "/var/lib/xfstests", path = "var/lib/xfstests"),
        image.ops.run(["bash", image.ops.source("build/fstests-users.sh")]),
        image.ops.write_file(
            "/usr/lib/tmpfiles.d/fsgqa.conf",
            "".join(["d /home/{0} 0700 {0} {0}\n".format(user) for user in ("fsgqa", "fsgqa2", "123456-fsgqa")]),
        ),
    ],
)

# The kernel under test on top of either: its modules and its selftests. Every program the tests run
# has to find its libraries in the image.
KERNEL_OPS = [
    image.ops.copy(":kernel", "/usr/lib/modules", path = "modules"),
    image.ops.copy(":kernel", "/usr/lib/kernel/selftests", path = "selftests"),
    image.ops.depmod(),
    image.ops.run(
        ["bash", image.ops.source("build/check-libs.sh"), "/usr/lib/kernel/selftests", "/var/lib/xfstests"],
        chroot = True,
    ),
]

# The disk of mkosi-kernel's setup: the root, and two partitions for the test suites.
PARTITIONS = [
    image.partition(
        type = "root",
        label = "root",
        filesystem = "ext4",
        copy_files = ["/"],
        size_min = "5G",
        size_max = "5G",
    ),
] + [
    image.partition(
        type = "linux-generic",
        name = label,
        label = label,
        filesystem = "ext4",
        size_min = "5G",
        size_max = "5G",
    )
    for label in ("fsdevel1", "fsdevel2")
]

image.disk(
    name = "vfs",
    bootable = False,
    parent = ":base",
    ops = KERNEL_OPS,
    definitions = PARTITIONS,
)

image.disk(
    name = "vfs-fstests",
    bootable = False,
    parent = ":fstests-base",
    ops = KERNEL_OPS,
    definitions = PARTITIONS,
)

# The kernel command line of the CI's mkosi-kernel setup, plus where the root is, as there is no
# initrd to find it.
CMDLINE = [
    "root=PARTLABEL=root",
    "rootfstype=ext4",
    "rw",
    "enforcing=0",
    "systemd.mask=var-lib-nfs-rpc_pipefs.mount",
    "debug",
    "no_console_suspend",
    "systemd.firstboot=no",
]

# Each boots the kernel under test straight into a test suite. Its unit exits the guest with 123
# when the suite passes, which systemd-vmspawn exits with.
[
    image.vm(
        name = suite + "-vm",
        image = ":vfs" if suite == "selftests" else ":vfs-fstests",
        linux = ":kernel[bzImage]",
        cmdline_extra = CMDLINE + ["systemd.unit=" + unit],
        cpus = 4,
        ram = "8G",
        vmspawn_args = ["--console=read-only"],
    )
    for suite, unit in [
        ("selftests", "vfs-selftests.service"),
        ("xfstests", "xfs-fstests.service"),
        ("ovl-fstests", "ovl-fstests.service"),
    ]
]
