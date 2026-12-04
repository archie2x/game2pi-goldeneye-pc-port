# GoldenEye 007: a native ARM64 PC port of the N64 game (not emulated).
# Run by game2pi-launcher from inside this folder.
#
#   ge007.aarch64     the game, built by game2pi-goldeneye-pc-port (make build)
#   data/             models and collision data converted from the ROM at build
#   original/         the US ROM; the game reads it at run time
#
# The port keeps its settings (ge007.ini), save (ge007.eep) and shader cache
# in data/ under the current directory, so it runs from $SAVES: $SAVES/data
# holds those files plus links to the ROM and the converted data here.
# The game has no quit button of its own: Star pressed twice ends it.
here=$PWD
mkdir -p "$SAVES/data"
ln -sfn "$here/original/GoldenEye 007.z64" "$SAVES/data/ge007.ntsc-final.z64"
for d in pcmodels-ntsc-final pccg-ntsc-final; do
    ln -sfn "$here/data/$d" "$SAVES/data/$d"
done
cd "$SAVES"
exec game2pi-quit-on-star 2 "$here/ge007.aarch64"
