# vfs-test

CI and mailing list bridge for the Linux VFS subsystem. Runs as GitHub
Actions on the [linux-fsdevel/vfs](https://github.com/linux-fsdevel/vfs)
mirror. The test images are built and booted with
[tine](https://github.com/amutable/tine).

## Overview

Three scheduled workflows keep the mirror in sync, turn mailing list
patches into pull requests, and build+test every branch that changes:

```
kernel.org/vfs.git                      Patchwork (linux-fsdevel)
  vfs.all ──┐                                │
  vfs.base ─┤  sync.yml (daily)              │  bridge.yml (every 2h)
  vfs.fixes ┘      │                         │       │
                   ▼                         ▼       │
         GitHub linux-fsdevel/vfs                    │
           vfs.all.ci  ◄── test.yml added            │
           vfs.base.ci ◄── test.yml added            │
           vfs.fixes.ci◄── test.yml added            │
           pw/<id>/... ◄─────────────────────────────┘
                    │
                    ▼
       test.yml (on push) ── calls vfs-ci.yml in this repository
                    │
           ┌────────┴────────┐
           ▼                 ▼
     build (fedora)    build (debian)
           │                 │
     ┌─────┼─────┐     ┌─────┼─────┐
     ▼     ▼     ▼     ▼     ▼     ▼
  selftests xfstests ovl-fstests (per distribution)
```

## Workflows

### sync.yml -- Mirror kernel.org to GitHub

Runs once a day. Clones vfs.git from kernel.org, force-pushes the clean
branches (vfs.all, vfs.base, vfs.fixes) to GitHub, then creates
matching `.ci` branches that add `.github/workflows/ci/test.yml` from
this repository. That workflow calls `vfs-ci.yml` of this repository at
the last commit that changed it, so each `.ci` branch is tested with the
CI it was synced with. Only pushes a `.ci` branch when its tree actually
changes, so existing pw/ branches don't needlessly diverge.

vfs.base follows mainline: it is the newest tag in Linus' tree, unless
vfs.base on kernel.org already contains that tag. So it moves on with
every release candidate, and pushing a newer vfs.base to kernel.org
still takes precedence.

### bridge.yml -- Mailing list to pull request bridge (ml2pr)

Runs every two hours. Queries the Patchwork API for patch series
delegated to the VFS maintainer, applies them with `b4`, and opens pull
requests on GitHub targeting `vfs.base.ci`. This triggers CI
automatically. Each series is applied on `vfs.base` as it is when the
series arrives. Open PRs are not rebased when `vfs.base` moves, so
they are not tested again.

The bridge also:
- Closes PRs when a newer version of the series supersedes them.
- Closes PRs when all patches have been merged upstream (patch-id
  comparison against `vfs.base`).
- Closes PRs that have gone stale (older than 14 days).

### vfs-ci.yml -- Build and test

Called by `test.yml` on every push to any branch except the clean mirror
branches and `pw/**`, and on every pull request:

| Arch   | Toolchain | Distributions  | Test suites                        |
|--------|-----------|----------------|------------------------------------|
| x86_64 | gcc       | Fedora, Debian | selftests, xfstests, ovl-fstests   |

A build job per distribution builds the kernel under test, its modules
and selftests, fstests, and the two test disks, and uploads them as an
artifact (see `scripts/pack-vms.py`). A test job per distribution and
test suite then boots the kernel and disk of its suite in a VM with
`systemd-vmspawn` from tine's tools box (see `scripts/run-vm.py`). The
guest boots straight into the systemd unit of the suite, which exits it
with 123 when the suite passes; anything else is a failure.

The test runs leave their logs, the fstests results and the kernel log
in `/var/lib/vfs-ci/results` in the guest, which the test job binds to a
directory of the runner and uploads as the `results-<distro>-<suite>`
artifact.

## Test suites

### VFS selftests

Runs the kernel's in-tree selftests for VFS-related subsystems:

- `mount`, `mount_setattr`, `filelock`, `tmpfs`
- `pidfd`, `pid_namespace`, `cachestat`

Known-flaky tests (`filesystems:file_stressor`, `filelock:ofdlocks`) are
denylisted.

### XFS fstests

Runs `xfstests -g quick` on XFS, with the two partitions of the test disk
labeled `fsdevel1` and `fsdevel2` as test and scratch devices.

### Overlayfs fstests

Same as XFS fstests but additionally runs the `overlay/union` test
group with `-overlay`.

Both fstests suites skip tests that are flaky or can't pass in the VMs.
Tests that fail on mainline still run, but a run in which nothing else
fails passes. Both lists are in `guest/usr/lib/vfs-ci/vfs-ci-lib.sh`.

## The tine project

The repository is a tine project. tine is pinned in `tine/tine.lock.json`
and `tine/bin/tine` clones the pinned commit into `tine/tine/` on first
use. `BUCK` declares:

- **linux** -- the kernel under test. The directory is empty in the
  repository: a kernel checkout is mounted over it with `tine mount`.
- **kernel** -- builds the kernel with `kernel.config`, its modules, and
  its selftests (`build/kernel.sh`) in a box of the image's distribution.
- **fstests** -- builds fstests and unionmount-testsuite at the commits
  pinned in `BUCK` (`build/fstests.sh`).
- **base**, **fstests-base** -- the layers of the test images that don't
  depend on the kernel under test: the packages, the files under
  `guest/`, and for fstests its build, its users and their homes.
- **vfs**, **vfs-fstests** -- the test disks: the kernel's modules and
  selftests on top of `base` and `fstests-base`, a root partition and
  the two partitions the test suites use. Building one checks that every
  program the tests run finds its libraries (`build/check-libs.sh`).
- **selftests-vm**, **xfstests-vm**, **ovl-fstests-vm** -- boot the
  kernel under test with the disk of the suite, straight into the unit of
  the suite.

Each image and VM exists once per distribution, as `<name>.fedora` and
`<name>.debian`.

## Running locally

tine needs Linux 6.16 or newer with unprivileged user namespaces,
python3, git, `/dev/kvm`, and `/dev/vhost-vsock` for the exit status of
the VM (`modprobe vhost_vsock`). See tine's README for the details.

```
tine/bin/tine mount add linux ~/src/linux
tine/bin/tine buck run //:selftests-vm.fedora
tine/bin/tine buck run //:xfstests-vm.debian
```

`buck run` builds whatever the VM needs and boots it. It exits with 123
when the suite passes. Building the kernel again after a change to the
kernel tree reuses everything that doesn't depend on it.

## Repository layout

```
.github/
  workflows/
    bridge.yml               # ml2pr scheduled workflow
    keepalive.yml            # keeps the scheduled workflows enabled
    sync.yml                 # kernel.org mirror sync
    vfs-ci.yml               # build and test, called by ci/test.yml
    ci/test.yml              # CI entry point, copied into the .ci branches
BUCK                         # the test images and VMs
PACKAGE                      # the distributions the images are built for
rules.bzl                    # rules that build the kernel and fstests in boxes
build/                       # the scripts those rules and the images run
kernel.config                # kernel config
guest/                       # files installed into the test images
  usr/lib/systemd/system/    # test runner service units
  usr/lib/vfs-ci/            # test runner scripts
scripts/
  ml2pr.mjs                  # mailing list to PR bridge
  pack-vms.py                # collects the VMs of a build job
  run-vm.py                  # boots a VM in a test job
tine/                        # tine's pin and command
package.json                 # npm deps (octokit for ml2pr)
```
