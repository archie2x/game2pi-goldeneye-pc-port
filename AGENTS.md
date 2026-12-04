# game2pi-goldeneye-pc-port

Builds GoldenEye 007 for game2pi, a Raspberry Pi 5 (8 GB, Raspberry Pi OS,
arm64, AMD GPU over PCIe, desktop OpenGL) running Pegasus. The game is
jkdansereau/goldeneye-pc-port, a native PC port of the N64 decompilation that
reads the US ROM at run time. Nothing is emulated.

## State (2026-12-04)

- Installed on the Pi from game2pi 7982bd82 (upstream v0.7.0 + PR #168 + our
  build fixes). Not yet played on this build. The build played before was
  #168 on the older main fda76b69.
- `source/` is a submodule pointing to archie2x-upstream/goldeneye-pc-port,
  branch game2pi:
  - upstream main (10862b42, v0.7.0 plus release-note commits)
  - merge of upstream PR #168 (basinwebb-ctrl, open, "Run on arm64 Linux
    (Raspberry Pi 5)"), conflicts resolved here
  - build/cross-sysroot-gcc15-math: host headers from the sysroot when
    cross-compiling, and a <math.h> shim for GCC 15. Not proposed upstream
    yet; the drafts in build/old-gamepi/goldeneye-upstream/drafts predate
    v0.7.0 and need updating (new base, macOS SDK branch).
- Nothing of ours is upstream. Never force-push a branch that has a PR.

## Build and install

- `make build` cross-builds source/ (must be clean) with Homebrew's
  aarch64-unknown-linux-gnu GCC (the port needs -fplan9-extensions) and
  cmake/aarch64-linux-gnu-gcc.cmake, against the sysroot found from
  GAME2PI_TOOLCHAIN in ~/.config/game2pi/local.mk. It then converts the ROM into
  data/pcmodels-ntsc-final and data/pccg-ntsc-final with upstream's
  prepare-assets.py. The ROM is needed once (--rom or GE007_ROM) and is
  copied to source/data/ge007.ntsc-final.z64, which git ignores. Output:
  build/stage. Never commit anything from the ROM.
- `make install` copies the stage, the launcher (as `GoldenEye 007.game`) and
  TODO.md to `/srv/GAMES/GoldenEye 007.game` on PI_HOST. On the first install
  it copies the ROM from /srv/ROMs/orig/n64 into original/. The previous
  executable is kept as ge007.aarch64.previous. Saves are untouched.
- `make install` also installs the Pegasus entry (titles/goldeneye-007/pegasus.txt
  and pegasus-manual.txt) and the art. The art is pulled from the ES-DE scrape
  (ADMIN_USER's ~/ES-DE/downloaded_media/n64) into build/pegasus, renamed to
  Pegasus's names, and copied over ssh as the game2pi user into its Pegasus
  metafiles (media/GoldenEye 007/). Restart Pegasus to see changes.
- No sudo in scripts.
- The launcher runs the game from $SAVES: the port keeps ge007.ini, ge007.eep
  and ge007.shaders in ./data, which links to the ROM and converted data.
- build/old-gamepi/ has gamepi's earlier clones, patches, scripts and build
  output. Reference only.

## Rules

- No patches. Source changes are commits on a topic branch of the fork, merged
  into game2pi.
- I test a build before fixes for it are pushed.
- No private information in the repo.
- Commit messages: plain English, short, no Co-Authored-By lines.
- History goes in NOTES.md, newest last.
