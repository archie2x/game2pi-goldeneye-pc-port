#!/bin/sh
# install.sh: copy build/stage and the title files into the title folder on the
# Pi. Saves are not touched. The previous executable is kept as
# ge007.aarch64.previous. On the first install the ROM is copied into
# original/ from /srv/ROMs/orig/n64 (checked against the US release's SHA-1).
# Settings from ~/.config/game2pi/local.mk (or $GAME2PI_CONFIG): PI_HOST.
set -eu
cd "$(dirname "$0")/.."
cfg=${GAME2PI_CONFIG:-$HOME/.config/game2pi/local.mk}
[ -f "$cfg" ] && . "$cfg"
host=${PI_HOST:-game2pi}
dest="/srv/GAMES/GoldenEye 007.game"
rom="/srv/ROMs/orig/n64/GoldenEye 007.z64"
sha1=abe01e4aeb033b6c0836819f549c791b26cfde83
title=titles/goldeneye-007
[ -f build/stage/ge007.aarch64 ] || { echo "install.sh: nothing staged; run make build" >&2; exit 1; }
if ssh "$host" pgrep -x ge007.aarch64 >/dev/null; then
    echo "install.sh: the game is running on $host; quit it first" >&2; exit 1
fi
ssh "$host" "set -e; mkdir -p '$dest/original'; cd '$dest'
    [ ! -f ge007.aarch64 ] || cp -p ge007.aarch64 ge007.aarch64.previous
    if [ ! -f 'original/GoldenEye 007.z64' ]; then
        [ \"\$(sha1sum '$rom' | cut -d' ' -f1)\" = $sha1 ] ||
            { echo 'install.sh: $rom is missing or not the US release' >&2; exit 1; }
        cp '$rom' original/
    fi"
# -s keeps the spaces in the remote path. data/ holds only what the build
# converted from the ROM, so --delete just drops what the new build no longer has.
rsync -s -rlt --delete --chmod=Dg+s,ug+rwx,o+rx,Fug+rw,o+r build/stage/data/ "$host:$dest/data/"
rsync -s -lt --chmod=ug+rwx,o+rx build/stage/ge007.aarch64 "$host:$dest/"
rsync -s -lt --chmod=ug+rw,o+r build/stage/LICENSE build/stage/NOTICE build/stage/SOURCE.txt \
    "$title/TODO.md" "$host:$dest/"
rsync -s -lt --chmod=ug+rw,o+r "$title/launch.sh" "$host:$dest/GoldenEye 007.game"
ssh "$host" "cd '$dest' && sha256sum ge007.aarch64 | cut -c1-8 && tail -1 SOURCE.txt"

# Pegasus (the game2pi account's Flatpak): the entry, the manual's entry, and
# the art. The art comes from ES-DE's scrape on the Pi, through build/pegasus
# on the Mac, renamed to Pegasus's asset names; build/pegasus keeps it once
# ES-DE is gone. Pegasus's folder is written over ssh as game2pi.
meta=.var/app/org.pegasus_frontend.Pegasus/config/pegasus-frontend/metafiles
esde="/home/${ADMIN_USER:-$USER}/ES-DE/downloaded_media/n64"
stem="GoldenEye 007"
art="build/pegasus/media/GoldenEye 007"
mkdir -p "$art" build/pegasus/es-de
if ssh "$host" test -d "'$esde'"; then
    rsync -s -rt --prune-empty-dirs --include='*/' --include="$stem.*" --exclude='*' \
        "$host:$esde/" build/pegasus/es-de/
fi
for pair in covers:boxFront backcovers:boxBack marquees:logo screenshots:screenshot \
            titlescreens:titlescreen fanart:background physicalmedia:disc videos:video manuals:manual; do
    for f in "build/pegasus/es-de/${pair%%:*}/$stem".*; do
        if [ -f "$f" ]; then cp -p "$f" "$art/${pair#*:}.${f##*.}"; fi
    done
done
rsync -s -rt --chmod=Du=rwx,go=rx,Fu=rw,go=r "$art" "game2pi@$host:$meta/media/"
rsync -s -t --chmod=u=rw,go=r "$title/pegasus.txt" "game2pi@$host:$meta/GoldenEye 007.metadata.pegasus.txt"
rsync -s -t --chmod=u=rw,go=r "$title/pegasus-manual.txt" "game2pi@$host:$meta/GoldenEye 007 manual.metadata.pegasus.txt"
echo "Pegasus: restart it to pick up changes"
