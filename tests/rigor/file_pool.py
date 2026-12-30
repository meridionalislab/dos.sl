"""measure dos system file and sharing limits with ordinary disk files."""
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from images import ROOT
from system import screen

# five job slots, open count, primary and extended errors, bh/bl, ch,
# then three more opens before and after the last alias closes.
REPORT = struct.Struct('<5B4HB3H')
SETTINGS = [
    ('', '', 0, ' >OUT', 10),
    ('files=8', '', 0, '', 10),
    ('files=9', '', 0, ' <CONFIG.SYS', 10),
    ('files 10', '', 0, ' >NUL', 10),
    ('files = 11', '', 0, ' <CONFIG.SYS >NUL', 10),
    ('files=20', '', 0, ' >OUT', 20),
    ('files=255', '', 1, '', 254),
    ('files=14\r\nfiles=10', '', 0, '', 20),
    ('files=14\r\nfiles=256', '', 0, '', 20),
    ('files=7', '', 0, '', 10),
    ('files=abc', '', 0, '', 10),
    ('files=11,4', '', 0, '', 10),
    ('files=+11', '', 0, '', 10),
    ('files=', '', 0, '', 10),
    ('files=180', 'share', 0, ' >OUT', 90),
    ('files=180', 'share /nc', 0, ' >OUT', 90),
    ('files=180', 'share /f:1', 0, ' >LONGNAME.DAT', 90),
    ('files=180', 'share /f:2100', 0, ' >OUT', 90),
    ('files=180', 'share /f:2101', 0, ' >OUT', 90),
    ('files=180', 'share /f:2400', 0, ' >OUT', 100),
    ('files=180', 'share /f:4096', 1, ' >OUT', 120),
    ('files=180', 'share', 3, ' >OUT', 45),
    ('files=180', 'share', 6, ' <CONFIG.SYS >OUT', 32),
    ('files=180', 'share /f:4000 /l:2000', 5, '', 70),
    ('files=14', 'share', 0, ' >OUT', 15),
]


def probe(variant, config, share, depth, io, count, fragment=False):
    with tempfile.TemporaryDirectory() as td:
        folder = Path(td)
        disk = folder / 'input.img'
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        path = '12345678\\' * depth
        commands = ['@echo off', share, f'pool {path}F000000.TST{io}', 'echo commands complete', '']
        if fragment:
            commands[2] = 'pool'
        files = {'CONFIG.SYS': (config + '\r\n').encode(), 'POOL.COM': client(folder, 'share_frag' if fragment else 'file_pool'),
                 'AUTOEXEC.BAT': '\r\n'.join(commands).encode()}
        if fragment:
            files['TRUNCATE.DAT'] = b'unchanged'
        for name, data in files.items():
            subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
        dest = '::'
        for _ in range(depth):
            dest += '/12345678'
            subprocess.run(['mmd', '-i', disk, dest], check=True)
        if fragment:
            subprocess.run(['mcopy', '-i', disk, '-', dest + '/LONGNAME.DAT'], input=b'long', check=True)
            dest = '::'
        names = [folder / f'F{i:06d}.TST' for i in range(count)]
        for name in names:
            name.touch()
        subprocess.run(['mcopy', '-o', '-i', disk, *names, dest + '/'], check=True)
        tree = reference.boot(folder, disk, variant)
        result = tree.get('RESULT.BIN', b'')
        if fragment:
            assert len(result) == 48, (variant, result, screen(folder))
            return struct.unpack('<24H', result), tree.get('TRUNCATE.DAT'), tree.get('NEWNAME.DAT')
        assert len(result) == REPORT.size, (variant, config, share, screen(folder))
        return REPORT.unpack(result), screen(folder)[2:-2]


def exercise():
    if not reference.REFERENCE.is_file():
        print('system file comparisons skipped, original release absent')
        return
    for case in SETTINGS:
        expected = probe('reference', *case)
        for variant in reference.PORTS:
            result = probe(variant, *case)
            if result != expected:
                raise RuntimeError(f'{case} expected {expected}, {variant} returned {result}')
        print(f'both ports matched {case} at {expected[0][5]} simultaneous opens', flush=True)
    fragment = ('files=100', 'share', 4, '', 76, True)
    expected = probe('reference', *fragment)
    assert expected[0][-10:] == (0, 0, 0, 0, 5, 32, 0, 0, 0, 0), expected
    assert expected[1:] == (b'unchanged', None), expected
    for variant in reference.PORTS:
        result = probe(variant, *fragment)
        if result != expected:
            raise RuntimeError(f'fragmented SHARE expected {expected}, {variant} returned {result}')
    print('both ports matched SHARE compaction, alias lifetimes and failed file changes')


if __name__ == '__main__':
    exercise()
