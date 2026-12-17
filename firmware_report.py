#!/usr/bin/env python
#
# Reports what each built firmware needs from the Daisy Seed. The Seed comes
# with 65 MB of RAM or as a cheaper 1 MB version that leaves out the 64 MB
# SDRAM chip; a firmware that places anything in the SDRAM only runs on the
# 65 MB one. Prints a markdown table and, with --json, writes the same
# numbers for the web flasher, e.g.
# `python firmware_report.py --json artifacts/firmwares.json`.
#
import argparse
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "src"
FLASH_SIZE = 128 * 1024
SDRAM_START = 0xC0000000
SDRAM_END = SDRAM_START + 64 * 1024 * 1024


def sections(elf):
    out = subprocess.run(["arm-none-eabi-size", "-A", "-d", str(elf)],
                         check=True, capture_output=True, text=True).stdout
    for line in out.splitlines():
        parts = line.split()
        if len(parts) == 3 and parts[1].isdigit() and parts[2].isdigit():
            yield parts[0], int(parts[1]), int(parts[2])


def report(folder):
    name = folder.name
    elf = folder / "build" / "{}.elf".format(name)
    binary = folder / "build" / "{}.bin".format(name)
    if not elf.exists() or not binary.exists():
        return None
    sdram = sum(size for _, size, addr in sections(elf)
                if SDRAM_START <= addr < SDRAM_END and size)
    return {
        "flash": binary.stat().st_size,
        "sdram": sdram,
        "seeds": ["65MB"] if sdram else ["1MB", "65MB"],
    }


def kib(n):
    return "{:.1f} KB".format(n / 1024)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=pathlib.Path,
                        help="also write the report to this file")
    args = parser.parse_args()

    firmwares = {}
    for folder in sorted(path.parent for path in SRC.glob("*/Makefile")):
        result = report(folder)
        if result is None:
            print("{} is not built, run: pixi run build".format(folder.name),
                  file=sys.stderr)
            return 1
        firmwares[folder.name] = result

    print("| Firmware | Flash | SDRAM | Runs on Seed |")
    print("| -------- | ----- | ----- | ------------ |")
    for name, r in firmwares.items():
        flash = "{} ({:.0f} %)".format(kib(r["flash"]),
                                       100 * r["flash"] / FLASH_SIZE)
        sdram = kib(r["sdram"]) if r["sdram"] else "-"
        seed = " and ".join(s.replace("MB", " MB") for s in r["seeds"])
        print("| {} | {} | {} | {} |".format(name, flash, sdram, seed))

    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps({"firmwares": firmwares}, indent=2)
                             + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
