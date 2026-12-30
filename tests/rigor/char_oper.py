"""getset $char_oper register effects and command's relocated transient code."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from copy_file import LAYOUTS
from dos_services import client
import images
import reference
from system import put, screen


def report(before, after):
    # ax, dx and the incoming carry, followed by ah=59h's invalid handle.
    records = ((0, before, 1), (2, 255, 0), (3, 0, 1), (2, 255, 1),
               (255, 0x35, 0), (255, 0x36, 1), (1, after, 1), (0, after, 0))
    return b''.join(struct.pack('<HHB', 0x3700 | al, 0xa500 | dl, carry)
                    for al, dl, carry in records) + b'\x06\x00'


def exercise(folder, layout=None):
    disk = folder / 'source.img'
    variants = ['native', 'assembly']
    batch = ['@echo off', 'char>old', 'char reset>new']
    expected = {'OLD': report(47, 45), 'NEW': report(45, 47),
                'HIGH': b'relocated\r\n', 'LEVEL': b'correct\r\n'}
    if layout:
        bits, sectors, kib = layout
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                        disk, str(kib)], check=True)
    else:
        shutil.copyfile(reference.REFERENCE, disk)
        variants.insert(0, 'reference')
        batch.insert(2, 'command.com /c dir char.com>dir1')
        batch += ['command.com /c dir char.com>dir2',
                  'for %%i in (one two) do command.com /c echo %%i>>loop']
        expected['LOOP'] = b'one\r\ntwo\r\n'
    batch += ['relocate>high', 'if errorlevel 8 echo high>level',
              'if not errorlevel 8 if errorlevel 7 echo correct>level',
              'echo commands complete', '']
    put(disk, 'CHAR.COM', client(folder, 'char_oper'))
    put(disk, 'RELOCATE.COM', client(folder, 'relocate'))
    put(disk, 'AUTOEXEC.BAT', '\r\n'.join(batch).encode())
    for variant in variants:
        tree = reference.boot(folder, disk, variant)
        if variant == 'reference':
            for key, separator in [('DIR1', b'/'), ('DIR2', b'\\')]:
                assert b'Directory of  A:' + separator + b'\r\n' in tree[key]
                expected[key] = tree[key]
        for key, value in expected.items():
            assert tree.get(key) == value, (variant, key, tree.get(key), value, screen(folder))
        assert not screen(folder)[2:-2], (variant, screen(folder))
    print(variants, 'passed switch, device and relocation tests on', layout or 'the original disk')


def return_bounds(folder):
    disk = folder / 'bounds.img'
    shutil.copyfile(images.ROOT / 'bin/disk.img', disk)
    program = client(folder, 'relocate')
    assert program.endswith(bytes.fromhex('b8 07 4c cd 21'))
    put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    put(disk, 'SHORT.COM', program[:-4])
    put(disk, 'WHOLE.COM', program)
    cases = [(b'short.com', b'relocated\r\nInvalid program format\r\n'),
             (b'whole.com', b'relocated\r\n')]
    images.boot(folder, disk, cases, 'assembly')
    print('assembly restored the COM input bound after the far return')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as name:
        root = Path(name)
        return_bounds(root)
        if reference.REFERENCE.is_file():
            exercise(root)
        else:
            print('original COMMAND comparison skipped because reference.img is absent')
        for index, layout in enumerate(LAYOUTS):
            sub = root / str(index)
            sub.mkdir()
            exercise(sub, layout)
