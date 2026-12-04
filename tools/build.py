#!/usr/bin/env python3
"""Cross-build the GoldenEye 007 PC port for the Pi on the Mac, and stage it.

Builds whatever source/ has checked out (normally the fork's game2pi branch).
The port needs GCC (-fplan9-extensions), so it uses Homebrew's
aarch64-unknown-linux-gnu cross GCC (cmake/aarch64-linux-gnu-gcc.cmake)
against the Pi's sysroot, the folder next to GAME2PI_TOOLCHAIN's cmake/.

The game also needs two folders converted from the ROM (pcmodels-ntsc-final,
pccg-ntsc-final). Upstream's release converts on first launch with a bundled
program; here upstream's Python converter (standard library only) runs on the
Mac instead. It needs your own US ROM: pass --rom once, or set GE007_ROM. It is
copied to source/data/ge007.ntsc-final.z64 (ignored by git).

Output: build/stage/{ge007.aarch64, data/, LICENSE, NOTICE, SOURCE.txt}.
Settings (environment or ~/.config/game2pi/local.mk): GAME2PI_TOOLCHAIN,
GE007_ROM.
"""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source"
BUILD = ROOT / "build"
STAGE = BUILD / "stage"
ROM_SHA1 = "abe01e4aeb033b6c0836819f549c791b26cfde83"
SIDECARS = ("pcmodels-ntsc-final", "pccg-ntsc-final")


def setting(name):
    if os.environ.get(name):
        return os.environ[name]
    config = Path(os.environ.get("GAME2PI_CONFIG", Path.home() / ".config/game2pi/local.mk"))
    for line in config.read_text().splitlines() if config.exists() else ():
        key, sep, value = line.partition("=")
        if sep and key.strip() == name:
            return value.strip()
    return None


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("--rom", type=Path, default=setting("GE007_ROM"),
                    help="GoldenEye 007 (USA) .z64; needed once, for the conversion")
parser.add_argument("--jobs", type=int, default=8)
args = parser.parse_args()
toolchain = setting("GAME2PI_TOOLCHAIN")
if not toolchain:
    parser.error("set GAME2PI_TOOLCHAIN (see --help)")
TOOLCHAIN = ROOT / "cmake/aarch64-linux-gnu-gcc.cmake"
SYSROOT = Path(toolchain).resolve().parents[1] / "sysroot"


def run(*command, **kwargs):
    print("Running:", " ".join(map(str, command)), flush=True)
    return subprocess.run([str(part) for part in command], check=True, **kwargs)


def sha1(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha1").hexdigest()


if not (SYSROOT / "usr/include/SDL2/SDL.h").exists():
    parser.error("the toolchain's sysroot is missing; extract it first (gamepi toolchain/README.md)")
if not shutil.which("aarch64-unknown-linux-gnu-gcc"):
    parser.error("the GCC cross-compiler is required: "
                 "brew install messense/macos-cross-toolchains/aarch64-unknown-linux-gnu")
if subprocess.check_output(["git", "-C", SOURCE, "status", "--porcelain", "--untracked-files=no"], text=True).strip():
    parser.error("source/ has uncommitted changes; commit them on a branch first")

rom = SOURCE / "data/ge007.ntsc-final.z64"
if not rom.exists():
    if not args.rom:
        parser.error("pass --rom on the first build")
    if sha1(args.rom) != ROM_SHA1:
        parser.error("the ROM is not the expected US release (SHA-1 mismatch)")
    rom.parent.mkdir(exist_ok=True)
    shutil.copyfile(args.rom, rom)

os.environ["GAME2PI_SYSROOT"] = str(SYSROOT)
run("cmake", "-S", SOURCE, "-B", BUILD / "cmake", "-G", "Ninja",
    f"-DCMAKE_TOOLCHAIN_FILE={TOOLCHAIN}", "-DCMAKE_BUILD_TYPE=Release")
run("cmake", "--build", BUILD / "cmake", "--parallel", args.jobs)

# The converter, put together the way upstream's tools_pc/bundle-linux.sh
# does (without the frozen ge007-convert program), run on the Mac.
prep = BUILD / "prepare-assets"
shutil.rmtree(prep, ignore_errors=True)
for name in ("tools_pc/dist/prepare-assets/prepare-assets.py", "tools_pc/d43_emit.py",
             "tools_pc/d69_emit.py", "tools_pc/d88_emit.py", "tools_pc/d88_propdefs.py"):
    (prep / Path(name).name).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(SOURCE / name, prep / Path(name).name)
vendored = [SOURCE / "assets/obseg/file_resource_table.inc.c", *SOURCE.glob("scripts/filelist.?.csv"),
            *(p for p in (SOURCE / "assets").rglob("*") if p.name.lower() == "modelfileheader.inc.c")]
for path in vendored:
    target = prep / "vendor" / path.relative_to(SOURCE)
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(path, target)

shutil.rmtree(STAGE, ignore_errors=True)
STAGE.mkdir(parents=True)
run("python3", prep / "prepare-assets.py", "--rom", rom, "--out", STAGE)
for name in SIDECARS:
    if not (STAGE / "data" / name).is_dir():
        parser.error(f"the converter did not write {name}")
shutil.copy2(BUILD / "cmake/ge007.aarch64", STAGE / "ge007.aarch64")
for name in ("LICENSE", "NOTICE"):
    shutil.copyfile(SOURCE / name, STAGE / name)
head = subprocess.check_output(["git", "-C", SOURCE, "rev-parse", "HEAD"], text=True).strip()
(STAGE / "SOURCE.txt").write_text(f"https://github.com/archie2x-upstream/goldeneye-pc-port\ngame2pi {head}\n")
print("Staged:", STAGE)
