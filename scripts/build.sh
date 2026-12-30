#!/bin/sh
set -eu
cd "$(dirname "$(readlink -f "$0")")/.."
ulimit -s 65536
mkdir -p bin
tools=/code/C++/meridionalis/slang/bin/tools
if [ -x bin/tools/slangsc ]; then tools=bin/tools; fi
SLANGSC=${SLANGSC:-$tools/slangsc}
level=${OPT:-flash}
case "$level" in
    flash) profile=flash ;;
    O0|O1|O2|O3) profile="-$level" ;;
    *) echo "invalid optimization level" >&2; exit 2 ;;
esac
build_image() {
    image=$1
    source_file=$2
    shift 2
    # sys writes a dos guest boot record. the original msboot is an optional
    # local input, rebuilt by reference.py. keep the ports buildable without it.
    bootdir=bin/boot-$image
    mkdir -p "$bootdir"
    if test -f bin/reference/boot.bin; then
        echo '35bcb631947bc43b39d28b89f82f04427a0b2ca61bb4fd1158d5a21862eb562c  bin/reference/boot.bin' | sha256sum --status -c - || {
            echo "unexpected DOS boot template in bin/reference/boot.bin" >&2
            exit 1
        }
        cp bin/reference/boot.bin "$bootdir/msboot.bin"
    else
        dd if=/dev/zero of="$bootdir/msboot.bin" bs=512 count=1 status=none
    fi
    # /b reserves placeholder files. retain the 8086 bogusdos message
    # stub only. never copy the uninitialized tail of the utility's memory.
    if test -f bin/reference/FORMAT.COM; then
        dd if=bin/reference/FORMAT.COM of="$bootdir/stub" bs=1 skip=21815 count=102 status=none
        echo "e277dba68781804ab348ea0740190e85067d54a5f78885b8a809b4bea68666d8  $bootdir/stub" | sha256sum --status -c - || {
            echo "unexpected DOS format stub in bin/reference/FORMAT.COM" >&2
            exit 1
        }
        cat "$bootdir/stub" >>"$bootdir/msboot.bin"
    else
        dd if=/dev/zero bs=102 count=1 status=none >>"$bootdir/msboot.bin"
    fi
    # fdboot.asm contributes only the first 218 bootstrap bytes.
    # preserve the signature and partition entries separately at runtime.
    if test -f bin/reference/FDISK.EXE; then
        dd if=bin/reference/FDISK.EXE of="$bootdir/fdboot" bs=1 skip=44820 count=218 status=none
        echo "9e8137ee81be64693e5a976fa1d3b7573ba53fd1da9525aea06239debe7bdd90  $bootdir/fdboot" | sha256sum --status -c - || {
            echo "unexpected DOS FDISK bootstrap in bin/reference/FDISK.EXE" >&2
            exit 1
        }
        cat "$bootdir/fdboot" >>"$bootdir/msboot.bin"
    else
        dd if=/dev/zero bs=218 count=1 status=none >>"$bootdir/msboot.bin"
    fi
    (cd "$bootdir" && objcopy -I binary -O elf64-x86-64 -B i386:x86-64 \
        --rename-section .data=.rodata,alloc,load,readonly,data,contents msboot.bin msboot.o)
    if [ "$image" = native ]; then
        python3 scripts/kernel.py "$SLANGSC" "$profile" "$source_file"
        return
    fi
    status=0
    "$SLANGSC" "$profile" --metal --generic-cpu --link-arg "$bootdir/msboot.o" "$@" "$source_file" -o "bin/$image.bin" || status=$?
    if [ "$status" -ne 1 ]; then echo "failed to build $image" >&2; exit 1; fi
}
case "${1:-all}" in
    native) build_image native src/native.sl ;;
    assembly|asm|--assembly)
        SLANGAS=${SLANGAS:-$tools/slangas} python3 scripts/assemble.py
        objcopy -I binary -O elf64-x86-64 -B i386:x86-64 \
            --rename-section .data=.dos,alloc,load,readonly,code,contents bin/asm.bin bin/asm.o
        build_image assembly asm/image.sl --link-arg bin/asm.o ;;
    all) scripts/build.sh native; scripts/build.sh assembly ;;
    *) echo "usage: $0 [native|assembly|all]" >&2; exit 2 ;;
esac
test -f bin/disk.img || scripts/disk.sh
