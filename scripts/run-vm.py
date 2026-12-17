#!/usr/bin/env python3
"""Boot a VM that pack-vms.py packed, and exit with the exit status of the VM.

Runs systemd-vmspawn the way image.vm's runner does, so it belongs in a tine box with the VM stack,
such as tine//distribution:tools.box. A directory of the host given as second argument is bound into
the guest at /var/lib/vfs-ci/results, where the test runs leave their logs and results.

    run-vm.py <spec> [<results directory>]
"""

import json
import os
import sys
from pathlib import Path


def main() -> None:
    spec_path = Path(sys.argv[1]).resolve()
    spec = json.loads(spec_path.read_text())
    base = spec_path.parent

    cmd = ["systemd-vmspawn", "--network-user-mode"]
    vmspawn_args = iter(spec["vmspawn_args"])
    for arg in vmspawn_args:
        if arg == "--image":
            cmd += [arg, str(base / next(vmspawn_args))]
        elif arg.startswith("--linux="):
            cmd.append("--linux=" + str(base / arg.removeprefix("--linux=")))
        else:
            cmd.append(arg)
    cmd += [f"--set-credential={name}:{value}" for name, value in sorted(spec["credentials"].items())]

    if len(sys.argv) > 2:
        results = Path(sys.argv[2]).resolve()
        results.mkdir(parents=True, exist_ok=True)
        cmd.append(f"--bind={results}:/var/lib/vfs-ci/results")

    # vmspawn takes the kernel command line as its trailing arguments.
    cmd += spec["cmdline"]
    os.execvp(cmd[0], cmd)


if __name__ == "__main__":
    main()
