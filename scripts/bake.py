"""build an optimized native dos kernel and a standalone bios-bootable qcow2 disk."""

import argparse
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from check import ROOT, check_layout


def build(work, level):
    # each profile generates the same file names. run the normal native
    # recipe in a private tree, including a fresh copy of the sample disk.
    (work / 'scripts').mkdir()
    (work / 'bin').mkdir()
    for name in ('asm', 'examples', 'bin/reference', 'bin/tools'):
        (work / name).symlink_to(ROOT / name, target_is_directory=True)
    shutil.copytree(ROOT / 'src', work / 'src')
    for name in ('build.sh', 'disk.sh', 'kernel.py', 'statics.py'):
        shutil.copy2(ROOT / 'scripts' / name, work / 'scripts')
    env = dict(os.environ, OPT=level)
    if '/' in env.get('SLANGSC', ''):
        env['SLANGSC'] = str(Path(env['SLANGSC']).absolute())
    print(f'Building src/native.sl with -{level}', flush=True)
    subprocess.run(['scripts/build.sh', 'native'], cwd=work, env=env, check=True)
    check_layout('native', work / 'bin')


def make_loader(work, mkimage, modules):
    # grub passes only the arguments after the filename to multiboot.
    # ata-requested in the kernel looks for a trailing " dos-pio".
    config = work / 'grub.cfg'
    config.write_text('multiboot (hd0)/NATIVE.BIN native dos-pio\nboot\n')
    core = work / 'core.img'
    subprocess.run([mkimage, '-O', 'i386-pc', '-d', modules, '-p', '(hd0)/boot/grub',
                    '-c', config, '-o', core, 'biosdisk', 'fat', 'multiboot'], check=True)
    boot = bytearray((modules / 'boot.img').read_bytes())
    data = core.read_bytes()
    sectors = (len(data) + 511) // 512
    # a stock grub pc boot sector reads lba 1. its diskboot sector
    # then reads the rest of the contiguous core beginning at lba 2.
    if (len(boot) != 512 or boot[510:] != b'\x55\xaa' or any(boot[3:62])
            or struct.unpack_from('<Q', boot, 92) != (1,) or sectors < 2
            or struct.unpack_from('<QH', data, 500) != (2, sectors - 1)):
        raise SystemExit('Expected a GRUB i386-pc loader with a contiguous core at sector 1')
    return boot, data


def package(work, image, loader):
    boot, core = loader
    raw = work / 'dos.raw'
    # one unpartitioned fat12 volume on the primary ide master. keep
    # grub entirely in reserved sectors, outside the two fat copies.
    reserved = 1 + (len(core) + 511) // 512
    subprocess.run(['mkfs.fat', '-a', '--invariant', '-C', '-n', 'MSDOS', '-F', '12',
                    '-s', '2', '-R', str(reserved), raw, '4096'], check=True)
    with raw.open('r+b') as disk:
        header = disk.read(512)
        if struct.unpack_from('<HBH', header, 11) != (512, 2, reserved):
            raise SystemExit('Unexpected FAT12 sector layout')
        boot[3:62] = header[3:62]
        disk.seek(0)
        disk.write(boot)
        disk.write(core)
    seed = work / 'sample'
    seed.mkdir()
    subprocess.run(['mcopy', '-m', '-i', work / 'bin/disk.img', '::*', seed], check=True)
    subprocess.run(['mcopy', '-m', '-i', raw, *sorted(seed.iterdir()), '::/'], check=True)
    kernel = work / 'bin/native.bin'
    # give the kernel the same timestamp as the example programs.
    stamp = (seed / 'HELLO.COM').stat().st_mtime
    os.utime(kernel, (stamp, stamp))
    subprocess.run(['mcopy', '-m', '-i', raw, kernel, '::NATIVE.BIN'], check=True)
    subprocess.run(['mattrib', '-i', raw, '+h', '+s', '+r', '::NATIVE.BIN'], check=True)
    subprocess.run(['fsck.fat', '-n', raw], check=True)
    subprocess.run(['qemu-img', 'convert', '-c', '-f', 'raw', '-O', 'qcow2', raw, image], check=True)
    subprocess.run(['qemu-img', 'check', '-f', 'qcow2', image], check=True)
    subprocess.run(['qemu-img', 'compare', '-f', 'raw', '-F', 'qcow2', raw, image], check=True)


def main():
    os.environ['TZ'] = 'UTC'
    parser = argparse.ArgumentParser(prog='./bake.sh', description=__doc__)
    parser.add_argument('output', type=Path, nargs='?',
                        help='alternative output path (default regenerates ms-dos.qcow2)')
    parser.add_argument('--force', action='store_true', help='replace an existing alternative image')
    args = parser.parse_args()
    output = args.output.absolute() if args.output else ROOT / 'ms-dos.qcow2'
    replace = args.force or not args.output
    level = os.environ.get('OPT', 'O2')
    if level not in ('O1', 'O2', 'O3'):
        parser.error('use an optimized profile, OPT=O1, O2 or O3')
    if output.is_symlink() or (output.exists() and not output.is_file()):
        parser.error(f'expected a regular output file at {output}')
    if output.exists() and not replace:
        parser.error(f'{output} already exists. Choose a new path or use --force to replace it')
    mkimage = shutil.which('grub2-mkimage') or shutil.which('grub-mkimage')
    modules = Path(os.environ.get('GRUB_DIR', '/usr/lib/grub/i386-pc'))
    if not mkimage or not (modules / 'boot.img').is_file():
        parser.error('install GRUB BIOS tools and i386-pc modules, or set GRUB_DIR')
    for command in ('qemu-img', 'nasm', 'objcopy', 'mkfs.fat', 'fsck.fat', 'mcopy', 'mattrib'):
        if not shutil.which(command):
            parser.error(f'missing build tool {command}')
    (ROOT / 'bin').mkdir(exist_ok=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='bake-') as name:
        work = Path(name)
        loader = make_loader(work, mkimage, modules)
        build(work, level)
        with tempfile.TemporaryDirectory(dir=output.parent, prefix='.qcow2-') as dest:
            image = Path(dest) / 'dos.qcow2'
            package(work, image, loader)
            if replace:
                image.replace(output)
            else:
                os.link(image, output)
        # The disk build uses a private kernel. Keep its evidence separate
        # from the report for the loose image used by run.sh.
        reports = ROOT / 'bin/boot-baked'
        reports.mkdir(exist_ok=True)
        for filename in ('obligations.jsonl', 'verification.md'):
            (work / 'bin/boot-native' / filename).replace(reports / filename)
    print(f'Created {output}')
    print(f'Kernel verification in {reports / "verification.md"}')


if __name__ == '__main__':
    main()
