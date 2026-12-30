#!/bin/sh
set -eu
cd "$(dirname "$(readlink -f "$0")")/.."
display=none
persist=0
for arg in "$@"; do
    case "$arg" in
        --vga) display=gtk ;;
        --persist) persist=1 ;;
        -h|--help) echo 'usage: ./launch.sh [--vga] [--persist]'; exit 0 ;;
        *) echo 'usage: ./launch.sh [--vga] [--persist]' >&2; exit 2 ;;
    esac
done

image=ms-dos.qcow2
disk=$image
if [ "$persist" = 1 ]; then disk=bin/drive.qcow2; fi
if [ ! -s "$disk" ] && [ ! -s "$image" ]; then
    echo "Missing $image. Restore the tracked image or run ./bake.sh." >&2
    exit 2
fi
if [ "$persist" = 1 ]; then
    if [ ! -e "$disk" ] && [ ! -L "$disk" ]; then
        mkdir -p bin
        temp=$(mktemp bin/drive.XXXXXX)
        trap 'rm -f "$temp"' EXIT
        cp "$image" "$temp"
        ln "$temp" "$disk"
        rm -f "$temp"
        trap - EXIT
    fi
    if [ ! -f "$disk" ] || [ ! -s "$disk" ] || [ ! -w "$disk" ] || [ "$disk" -ef "$image" ]; then
        echo "Expected a separate writable file at $disk" >&2
        exit 2
    fi
else
    disk="$disk,snapshot=on"
fi
exec qemu-system-x86_64 -machine pc -accel tcg -cpu qemu64 -m 96M -nic none \
    -vga std -display "$display" -monitor none -serial mon:stdio -no-reboot \
    -boot c -drive "file=$disk,format=qcow2,if=ide,index=0"
