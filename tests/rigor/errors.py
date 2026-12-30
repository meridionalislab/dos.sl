"""check primary and extended errors, including the saved far pointer."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client

# dos 4.00 ms_table.asm, getset.asm and the observed srvcall.asm result.
# each tuple gives primary ax, extended ax, class/action in bx and locus in ch.
REPORTS = (
    (0x5d00, 0x1234, 0x0502, 4), (0xbeef, 0x1234, 0x0502, 4),
    (2, 2, 0x0803, 2), (3, 3, 0x0803, 2), (80, 80, 0x0c03, 2),
    (12, 12, 0x0704, 1), (6, 6, 0x0704, 1), (15, 15, 0x0803, 2),
    (18, 18, 0x0803, 2), (18, 18, 0x0803, 2), (8, 8, 0x0104, 5),
    (5, 5, 0x0303, 2), (5, 5, 0x0303, 1),
)


def exercise(folder):
    disk = folder / 'source.img'
    variants = reference.PORTS
    if reference.REFERENCE.is_file():
        variants = ('reference', *variants)
        shutil.copyfile(reference.REFERENCE, disk)
    else:
        subprocess.run(['mkfs.fat', '--invariant', '-C', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    for name, data in [('TEMP.COM', client(folder, 'errors')), ('RO', b'x'),
                       ('AUTOEXEC.BAT', b'@echo off\r\ntemp>temp.out\r\necho commands complete\r\n')]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    subprocess.run(['mattrib', '-i', disk, '+r', '::RO'], check=True)
    expected = b''.join(struct.pack('<6H', primary, code, bx, ch * 256 + 0xaa, 0x3210, 0x7654)
                        for primary, code, bx, ch in REPORTS)
    for variant in variants:
        actual = reference.boot(folder, disk, variant)
        if actual.get('TEMP.OUT') != expected or actual.get('RO') != b'x':
            raise RuntimeError(f'{variant} unexpected extended errors {actual.get("TEMP.OUT")!r}')
    print(f"{len(REPORTS)} extended error reports and commit all passed on {', '.join(variants)}")


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
