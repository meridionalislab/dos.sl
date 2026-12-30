#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p bin
work=$(mktemp -d bin/disk.XXXXXX)
trap 'rm -rf "$work"' EXIT
mkfs.fat -C --invariant -n MSDOS -F 12 "$work/disk.img" 1440 >/dev/null
printf 'MS-DOS 4.00 on AMD64\r\n' >"$work/README.TXT"
printf '@ECHO OFF\r\nECHO Batch file running\r\nVER\r\nECHO ON\r\n' >"$work/DEMO.BAT"
nasm -f bin examples/hello.asm -o "$work/HELLO.COM"
nasm -f bin examples/readfile.asm -o "$work/READFILE.EXE"
for file in README.TXT DEMO.BAT HELLO.COM READFILE.EXE; do
    touch -d '1988-07-19 12:00:00 UTC' "$work/$file"
    TZ=UTC mcopy -m -i "$work/disk.img" "$work/$file" "::/$file"
done
mv "$work/disk.img" bin/disk.img
