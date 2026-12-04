# Notes

History, newest last. The first three sections were moved from gamepi's
docs/notes.md; paths in them (sources/, scripts/, patches/, build/) are
gamepi's and now live under build/old-gamepi/.

### GoldenEye native port, 2026-11-22

GoldenEye: three lines of work exist. The native port
jkdansereau/goldeneye-pc-port v0.5.0 (5c43e69) is the usable one: complete
campaign, OpenGL 3, SDL2, ROM read at run time, but x86-64 only, with ARM64
Linux parked upstream until after 1.0 pending an ABI review. kholdfuzion's
N64Recomp-based GoldenRecomp is unreleased and needs a specially rebuilt ROM;
SunJaycy/GoldenEye-Recomp is the Xbox 360 remaster on Windows.
scripts/build-goldeneye.py cross-builds the native port experimentally. It
needs GCC for -fplan9-extensions, so toolchain/cmake/aarch64-linux-gnu-gcc.cmake
uses the already-installed Homebrew aarch64-unknown-linux-gnu GCC 15.2 against
the Debian sysroot. patches/goldeneye/cross-host-headers.patch finds libc
headers in the sysroot and adds a <math.h> shim that libstdc++ 15 needs;
aarch64-64bit-host.patch extends 23 `__x86_64__` conditionals, upstream's
marker for its 64-bit host code paths, to ARM64. Result:
build/goldeneye/stage, ge007.aarch64 SHA256
31fa6115f37b6e237c76af30ab8ab2ae5c9b7f4babd6c0fa2cf479356214754c, a non-PIE
image at 0x20000000 with 64 KB alignment. In Docker it started and stopped at
"no ROM found". Whether it plays correctly on ARM64 is unknown: it compiles
and starts, nothing more, and upstream has not reviewed that path. Its fixed
mappings are at 64 KB-aligned addresses, so the 16 KB kernel should not be the
obstacle.

### First runs on the Pi, 2026-11-22

Reported GoldenEye did not boot. Its log on the NVMe showed it starting
(ROM mapped, GL 3.0 context, audio, both pads) and then SIGSEGV, preceded by
"sidecars for 'ntsc-final' are missing and no ge007-convert binary was
found". The port reads models and stage data from two files converted from
the ROM; upstream's release bundles a frozen converter that runs on first
launch, and this build staged none. That was an omission in the install, not
yet evidence about ARM64. The ROM was copied from the Pi's library to the
Mac's download cache (SHA-1 verified) and upstream's three pure-Python
converters were run there in the documented order; all reported "ALL CHECKS
PASSED" and produced pcmodels.bin (1.3 MB) and pccg.bin (3.7 MB), the sizes
the build guide states. Both were copied to goldeneye/data on the NVMe.
build-goldeneye.py now takes --rom to do this and stages the sidecars. Not yet
relaunched, so whether the ARM64 build gets past the logos is still unknown.

GoldenEye still crashed with the sidecars in place, at the same address:
texReadBits, reached from texLoad and lvlStageLoad in the title stage, with a
fault address equal to the low 32 bits of a stack address. The port's
libultra.c explains it: the game truncates stack-buffer pointers to u32, so
upstream maps every game-thread stack with MAP_32BIT, which exists only on
x86-64; on ARM64 the block compiled away and stacks stayed above 4 GiB. The
patch now also allocates them at explicit addresses from 0x30000000 with
MAP_FIXED_NOREPLACE, in the gap between the image and the module range
(aarch64-64bit-host.patch, now 299 lines). In the pinned Docker image with
the ROM, the sidecars, SDL's offscreen video and software GL, the rebuilt
binary ran the full 45 s, logged frame 2400 and exited cleanly on SIGTERM.
Executable SHA256 738fc884145ed547..., installed on the NVMe. Not yet run on
the Pi's 16 KB kernel or the AMD GPU.

GoldenEye then ran on the NVMe (menus, 2483 frames) and showed a black screen
at level start. Its watchdog logged "no frame rendered" and a gdb backtrace
of the live process put the main thread in load_bg_file, from lvlStageLoad.
The inlined sub_GAME_7F0B37EC walks specialportalarray until
&g_BgCurrentRoom, the next global in the source; GCC 15 for arm64 placed
levelentry_index between them (confirmed with nm), so the walk ran into
unrelated bytes and looped for ever on a u8 counter with a 0xFF upper bound.
This is the class the port documents as porting-notes D5 (loop bounds that
assume linker adjacency); its prescribed fix was applied under PORT: bound the
walk by the array's own size. A grep for the same shape found no other site.
In Docker, -level_33 (Dam), -level_09 (Bunker 1) and -level_22 (Statue) each
ran 40 s, reached frame 1800-2100, with no watchdog error or crash. The low-
stack allocation is confirmed working on the Pi (thread stacks at 0x307f...,
0x3202...). This build's data layout differs from upstream's x86-64 one, so
further D5 or D491-style instances that upstream never sees remain possible.
The fixed build is staged on the Mac but not installed: the hung process was
still running on the NVMe, and the harness declined a request to end it.

The fixed GoldenEye build (SHA256 a8054055fa1ec7e4...) was installed on the NVMe after I closed the hung game myself.

GoldenEye with the layout fix reached the mission intro and I confirmed it
plays. I asked to send the work upstream. Checking the tracker, which should
have been done before any patching, showed it was mostly there already: issue
#101 (arm64 / Raspberry Pi) and open pull request #168 "Run on arm64 Linux
(Raspberry Pi 5)" by basinwebb-ctrl, 2026-11-02, with the same three fixes
(x86-only guards, low thread stacks without MAP_32BIT, the specialportalarray
bound) plus two not found here: padTabPub stored as SDL_atomic_t spilling a
64-bit pointer, and a one-shot timer race. Asked why the work was done
without pulling that request; it was an oversight in the initial survey, which
read only the README and releases. Not in #168 or on main: the sysroot header
paths for cross-compiling and the <math.h> shim for libstdc++ 15.

My direction: build theirs and verify it. sources/goldeneye-pr168 is
pull/168/head (87ed56eb, on main fda76b69) plus only
patches/goldeneye/cross-host-headers.patch, which applied cleanly. It
cross-built with GCC 15.2; the regenerated sidecars are byte-identical to
v0.5.0's. In Docker the menu and -level_33, -level_09 and -level_23 each ran
35 s to frame 1800 with no watchdog error or crash. Installed on the NVMe as
build 87ed56eb, SHA256 757d412138bb3ef1..., replacing the locally patched
v0.5.0 build. Said upstream posts must not carry a "Generated with
Claude Code" line. Nothing has been posted upstream yet.
scripts/build-goldeneye.py still builds the v0.5.0 patch set and needs
repointing at #168 once I have confirmed it on the Pi.

### GoldenEye upstream preparation

Played the first mission on the #168 build: one 35-minute session,
125,400 frames, no errors in the log, clean quit. Prepared, not posted:
build/goldeneye-upstream/src, branch cross-sysroot-gcc15-math on upstream
main fda76b69, two commits (e5be4f8c sysroot header paths, bd38fba2 math.h
shim), authored as I with no attribution lines. Drafts of a comment for
#168 and the pull request text are in build/goldeneye-upstream/drafts.

Verification matrix, cross-compiled with Homebrew GCC 15.2 against a Debian
trixie amd64 sysroot exported from a throwaway container: unmodified main
fails in 33 translation units (host string.h/stdlib.h path); with the first
commit only gfx_pc.cpp fails (<cmath>); with both it links ge007.x86_64.
Confirmed in the headers: GCC 15's cmath has `#include <math.h>`, GCC 14's
`#include_next <math.h>`.

The x86-64 level run upstream asks for could not be done here. Under Docker
on Apple Silicon the x86-64 binary crashes in texReadBits with thread stacks
near 0x7fff...: the kernel is arm64 and does not act on MAP_32BIT, the same
failure arm64 had before the low-stack fix. A check with upstream's official
x86-64 release under the same emulation was declined by the harness. A real
x86-64 run still needs an x86-64 machine.

## Moved to the game2pi layout, 2026-12-04

Upstream moved on while this sat: main is at v0.7.0 (10862b42), 61 commits
past the fda76b69 the #168 build was played on, and #168 now conflicts with
it. Upstream's arm64 macOS work replaced most `__x86_64__` guards with
PLATFORM_64BIT, and D1223 fixed the same timer race #168 fixes. What #168
still adds on Linux arm64: low thread stacks (no MAP_32BIT there), the
specialportalarray bound in bg.c, and the animation table switch (upstream
limits it to Apple on arm64).

Fork archie2x-upstream/goldeneye-pc-port:
- main = upstream main.
- build/cross-sysroot-gcc15-math (5bfcca12, cf57c434): the two build fixes,
  now on v0.7.0. Upstream added a macOS SDK branch at the same spot, so the
  host include folder is chosen once: macOS SDK, else the sysroot, else
  beside the compiler.
- game2pi (7982bd82) = main + merge of pull/168/head (conflicts resolved to
  upstream's side except the three items above; findings.md keeps upstream's
  text, which reused D573) + merge of the build branch.

The ROM conversion now uses upstream's prepare-assets.py, put together the way
tools_pc/bundle-linux.sh does and run on the Mac. Its output is byte-identical
to the v0.5.0 converters' output.

The port keeps settings and saves in data/ under the current directory when
that exists, so the launcher runs it from $SAVES with links to the ROM and the
converted data. Installed as /srv/GAMES/GoldenEye 007.game (ge007.aarch64
SHA256 072fd5d2...); ge007.ini and ge007.eep were copied from the old
per-user install (~/.local/share/gamepi/goldeneye/data). Not yet started on
this build.
