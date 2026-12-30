#!/bin/sh
set -eu
cd "$(dirname "$(readlink -f "$0")")/.."
variant=native
case "${1:-}" in
    asm|assembly|--assembly) variant=assembly; shift ;;
    native) shift ;;
esac
display=none
persist=0
fixed=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --vga) display=gtk ;;
        --persist) persist=1 ;;
        --fixed)
            shift
            if [ "$#" = 0 ] || [ -n "$fixed" ] || [ ! -f "$1" ] || [ ! -w "$1" ]; then
                echo "expected one writable regular file for --fixed" >&2
                exit 2
            fi
            bytes=$(stat -Lc %s -- "$1")
            if [ "$bytes" -lt 2097152 ] || [ "$bytes" -gt 528482304 ] || [ $((bytes % 512)) != 0 ]; then
                echo "expected a fixed image of 2 to 504 MiB in whole sectors" >&2
                exit 2
            fi
            fixed=$1 ;;
        *) break ;;
    esac
    shift
done
if [ "$#" -gt $((1 + persist)) ]; then
    echo "usage: ./run.sh [native|assembly] [--vga] [--fixed image] [--persist] [disk.img [second.img]]" >&2
    exit 2
fi
if [ -n "$fixed" ]; then
    for volume in "$@"; do
        if [ "$fixed" -ef "$volume" ]; then
            echo "the fixed and floppy images must be distinct" >&2
            exit 2
        fi
    done
fi
if [ ! -s "bin/$variant.bin" ]; then
    if [ ! -x ./compile.sh ]; then
        echo "missing bin/$variant.bin and no compile.sh available" >&2
        exit 2
    fi
    ./compile.sh "$variant"
fi
if [ ! -f "bin/$variant.bin" ] || [ ! -s "bin/$variant.bin" ]; then
    echo "missing kernel bin/$variant.bin" >&2
    exit 2
elif [ "$#" = 0 ] && { [ "$persist" = 0 ] || [ ! -e bin/drive.img ]; } && [ ! -f bin/disk.img ]; then
    echo "missing bin/disk.img, supply a raw FAT volume image" >&2
    exit 2
fi
option=dos-pio
if [ "$persist" = 1 ]; then
    disk=${1:-bin/drive.img}
    if [ "$#" = 0 ] && [ ! -e "$disk" ]; then
        # gnu cp uses -n for no-clobber. the coreset cp uses it for byte ranges.
        if [ -x /usr/bin/cp ]; then
            /usr/bin/cp -n bin/disk.img "$disk"
        else
            cp -i bin/disk.img "$disk" </dev/null
        fi
    fi
    if [ "$#" = 2 ] && [ "$disk" -ef "$2" ]; then
        echo "the two raw image files must be distinct" >&2
        exit 2
    fi
    if [ "$#" = 0 ]; then set -- "$disk"; fi
    for volume in "$@"; do
        if [ ! -f "$volume" ] || [ ! -w "$volume" ]; then
            echo "expected a writable raw image file" >&2
            exit 2
        fi
        bytes=$(stat -Lc %s -- "$volume")
        if [ "$bytes" -lt 512 ] || [ "$bytes" -gt 4194304 ] || [ $((bytes % 512)) != 0 ]; then
            echo "expected one to 8192 whole sectors" >&2
            exit 2
        fi
    done
    path=$(realpath -- "$disk" | sed 's/,/,,/g')
    if [ "$#" = 2 ]; then
        other=$(realpath -- "$2" | sed 's/,/,,/g')
        option=dos-pio-pair
        set -- -drive "file=$path,format=raw,if=ide,index=0" \
            -drive "file=$other,format=raw,if=ide,index=2"
    else
        set -- -drive "file=$path,format=raw,if=ide,index=0"
    fi
elif [ -n "$fixed" ]; then
    disk=${1:-bin/disk.img}
    if [ ! -f "$disk" ]; then
        echo "expected a regular file for the private A image" >&2
        exit 2
    fi
    path=$(realpath -- "$disk" | sed 's/,/,,/g')
    set -- -drive "file=$path,format=raw,if=ide,index=0,snapshot=on"
else
    disk=${1:-bin/disk.img}
    if [ ! -f "$disk" ]; then
        echo "expected a regular file for the private A image" >&2
        exit 2
    fi
    # qemu interprets spaces and commas in multiboot module paths.
    # pass a single open image even if the host file name contains them.
    exec 3<"$disk"
    set -- -initrd /proc/self/fd/3
fi
if [ -n "$fixed" ]; then
    if [ "$fixed" -ef "$disk" ]; then
        echo "the fixed and floppy images must be distinct" >&2
        exit 2
    fi
    fixed=$(realpath -- "$fixed" | sed 's/,/,,/g')
    set -- -append "$option-fixed" "$@" -drive "file=$fixed,format=raw,if=ide,index=1"
elif [ "$persist" = 1 ]; then
    set -- -append "$option" "$@"
fi
exec qemu-system-x86_64 -machine pc -accel tcg -cpu qemu64 -m 96M -nic none \
    -vga std -display "$display" -monitor none -serial mon:stdio -no-reboot \
    -kernel "bin/$variant.bin" "$@"
