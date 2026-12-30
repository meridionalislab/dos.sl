"""int 21h/56h and share. compare register reports and all 21 metadata bytes."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from chkdsk import Volume, put, word
from dos_services import client
from listing import fixture
import reference
from rename import LAYOUTS

# a successful search for the next match ends with ax=12h and carry clear.
ERRORS = (
    3, 3, 3, 3, 5, 5, 3, 3, 5, 3, 3, 3, 3, 3, 2, 2, 3, 3, 3, 16, 16, 16,
    2, 3, 3, 3, 3, 3, 17, 17, 5, 5, 5, 5, 5, 5, 5, 5, 3, 3, 3, 3, 3, 3,
    3, 3, 3, 0, 2, 2, 16, 16, 2, 5, 5, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0,
)
REPORT = b''.join(struct.pack('<BHH', 255 if e else 0, e or 18, e) for e in ERRORS)
NAMES = {
    'SUB': 'FINAL', 'Z.TXT': 'PROTECT.TXT', 'HIDE': 'SHOWN', 'SYS': 'VISIBLE',
    'ABCDEF12.ABC': 'ABC.DEF', 'W': 'FINAL/NOTHING', 'X.TXT': 'TARGET',
    'T.B': 'TOOLONGN.LON', 'ZZZ': '../ZZZ',
}


def opened(share):
    rows = []
    for mode in (0, 1, 2, 16, 32, 48, 64, 65, 66):
        read = 5 if mode & 3 == 1 else 1
        status = (5, 83) if share and mode >= 16 else (18, 0)
        handles = (6, 6, 6, 6) if share and mode < 16 else (read, 0x3e02, read, 0x3e01)
        rows.append(struct.pack('<6H', *status, *handles))
    return b''.join(rows)


def metadata(disk, bits, names):
    vol = Volume(disk, bits)
    box = vol.entry(b'BOX        ')

    def lookup(folder, name):
        stem, _, ext = name.partition('.')
        field = f'{stem:<8}{ext:<3}'.encode()
        if folder is None:
            return vol.entry(field)
        start = vol.data + (word(vol.buf, folder + 26) - 2) * vol.unit
        return next(i for i in range(start, start + vol.unit, 32) if vol.buf[i:i+11] == field)

    for path in names:
        parent, _, name = path.partition('/')
        if not name:
            folder, name = box, parent
        else:
            folder = None if parent == '..' else lookup(box, parent)
        entry = lookup(folder, name)
        yield bytes(vol.buf[entry+11:entry+32])


def exercise(layout=None):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk, second = folder / 'start.img', folder / 'second.img'
        variants = reference.PORTS
        if layout is None:
            shutil.copyfile(reference.REFERENCE, disk)
            variants = ('reference', *variants)
            bits = 12
        else:
            bits, sectors, kib = layout
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            disk, str(kib)], check=True)
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', '12', second, '1440'], check=True)
        fixture(disk, bits, ())
        before = list(metadata(disk, bits, NAMES))
        put(disk, 'OPENED.COM', client(folder, 'rename_open'))
        put(disk, 'MOVE.COM', client(folder, 'rename_path'))
        lines = ['@echo off', 'if exist done goto finish', 'opened>plain', 'share',
                 'opened>shared', 'move>report', 'echo done>done', ':finish',
                 'echo commands complete', '']
        put(disk, 'AUTOEXEC.BAT', '\r\n'.join(lines).encode())
        expected = None
        for variant in variants:
            tree = reference.boot(folder, disk, variant, secondary=second)
            after = folder / f'{variant}.img'
            assert (folder / f'{variant}-b.img').read_bytes() == second.read_bytes()
            for name, result in [('PLAIN', opened(False)), ('SHARED', opened(True)), ('REPORT', REPORT)]:
                assert tree.get(name) == result, (variant, name, tree.get(name), result)
            assert list(metadata(after, bits, NAMES.values())) == before, variant
            files = {k: v for k, v in tree.items() if k.startswith('BOX/') or k == 'ZZZ'}
            assert files['BOX/TARGET'] == b'x' * 1000 and files['ZZZ'] == b'xx'
            assert files['BOX/FINAL/NOTHING'] == b'' and len(files) == len(NAMES)
            if expected is not None:
                assert files == expected
            expected = files
            reboot = folder / 'reboot'
            reboot.mkdir(exist_ok=True)
            assert reference.boot(reboot, after, variant, secondary=second) == tree
            assert list(metadata(reboot / after.name, bits, NAMES.values())) == before
        print(variants, 'matched 72 path renames and 18 open handle cases', layout or 'DOS 4.00')


if __name__ == '__main__':
    if reference.REFERENCE.is_file():
        exercise()
    else:
        print('original path rename comparison skipped because the archive is absent')
    for layout in LAYOUTS:
        exercise(layout)
