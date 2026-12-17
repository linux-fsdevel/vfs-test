#!/usr/bin/env python3
"""Pack the VMs of a build into one directory, for the jobs that run them.

Reads the `tine buck build --show-full-output` lines of `<suite>-vm.<distro>[spec]` targets on stdin.
Copies the disk and the kernel of each VM to the output directory, once each, and writes the VM's spec
next to them as `<suite>.json`, naming them relative to itself. run-vm.py boots such a spec.

    pack-vms.py <output directory> < outputs
"""

import json
import shutil
import sys
from pathlib import Path


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    packed: dict[Path, str] = {}

    def pack(path: str) -> str:
        real = Path(path).resolve()
        if real not in packed:
            if real.name in packed.values():
                raise SystemExit(f"pack-vms: two different files are named {real.name}")
            shutil.copyfile(real, out / real.name)
            packed[real] = real.name
        return packed[real]

    for line in sys.stdin:
        label, _, spec_path = line.strip().partition(" ")
        if not label.endswith("[spec]"):
            continue
        # root//:xfstests-vm.fedora[spec] -> xfstests
        suite = label.split(":", 1)[1].removesuffix("[spec]").rsplit(".", 1)[0].removesuffix("-vm")
        spec = json.loads(Path(spec_path).read_text())

        args = []
        vmspawn_args = iter(spec["vmspawn_args"])
        for arg in vmspawn_args:
            if arg == "--image":
                args += [arg, pack(next(vmspawn_args))]
            elif arg.startswith("--linux="):
                args.append("--linux=" + pack(arg.removeprefix("--linux=")))
            else:
                args.append(arg)
        spec["vmspawn_args"] = args
        spec["image"] = pack(spec["image"])
        spec["linux"] = pack(spec["linux"])

        (out / f"{suite}.json").write_text(json.dumps(spec, indent=2) + "\n")
        print(f"pack-vms: {suite}: {spec['image']}, {spec['linux']}")


if __name__ == "__main__":
    main()
