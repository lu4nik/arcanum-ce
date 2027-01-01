#!/bin/bash
# test.sh WORK_DIR: installs, updates and uninstalls on copies of the game
# from /Applications/Arcanum, compares every file with what was there before.
# ARCHIVES: a folder with the HD archives; without it HD is not tested.
cd "$(dirname "$0")"; T=${1:?work dir}; G=/Applications/Arcanum
S="$PWD/out/Arcanum Setup.app/Contents/MacOS/arcanum-setup"
pgrep -x arcanum-ce && { echo "the game is running"; exit 1; }
rm -rf "${T:?}"; mkdir -p "$T/base"
find $G -maxdepth 1 -type f -exec cp -c {} "$T/base/" \;
for d in data modules; do cp -cR $G/$d "$T/base/$d"; done
rm -rf "${T:?}/base/modules/Arcanum/Save" "${T:?}/base/data/art/tween"
sum() { (cd "$1" && find . -type f -not -path './data/proto/*' -print0 | sort -z | xargs -0 shasum -a 1); }
clone() { rm -rf "${T:?}/$1"; cp -cR "$T/base" "$T/$1"; }
same() { sum "$T/$1" > "$T/$1.after"; diff "$T/$1.sum" "$T/$1.after" > "$T/$1.diff" && echo "SAME $1" || { echo "DIFFERENT $1"; head -5 "$T/$1.diff"; }; }
clone a; clone b; rm -f "$T/b/Arcanum5.dat"; mkdir "$T/empty"
sum "$T/a" > "$T/a.sum"; sum "$T/b" > "$T/b.sum"; echo "files: $(wc -l < "$T/a.sum")"
echo "== engine, translation, descriptions"; "$S" --game "$T/a" --install engine,ua,aid; cat "$T/a/arcanum-setup/versions.ini"; ls "$T/a/arcanum-setup" "$T/a/data/proto"
echo "ours: $(wc -l < "$T/a/arcanum-setup/files.txt"), kept: $(find "$T/a/arcanum-setup/backup" -type f | wc -l)"
echo "== without UAP"; "$S" --game "$T/b" --install engine,ua
echo "== again, settings stay"; echo "MyLine=1" >> "$T/a/HighRes/config.ini"; "$S" --game "$T/a" --install engine,ua,aid; tail -1 "$T/a/HighRes/config.ini"
echo "== wrong folder"; "$S" --game "$T/empty" --install engine; echo "code $?"
if [ -n "$ARCHIVES" ]; then
  clone c; mkdir "$T/c/HighRes"; printf 'Width=1152\r\nLighting=0\r\nPath=x' > "$T/c/HighRes/config.ini"; sum "$T/c" > "$T/c.sum"
  echo "== HD"; "$S" --game "$T/c" --install engine,hd --archives "$ARCHIVES"; cat "$T/c/HighRes/config.ini"; echo; cat "$T/c/arcanum-setup/versions.ini"; ls "$T/c/lit25d_hd" | head; ls "$T/c/data/art/tween" | wc -l
  echo "== HD again"; time "$S" --game "$T/c" --install hd --archives "$ARCHIVES"
  "$S" --game "$T/c" --uninstall; same c
fi
echo "== uninstall"; for x in a b; do "$S" --game "$T/$x" --uninstall; same $x; done; ls -d "$T"/a/HighRes "$T"/a/arcanum-setup
