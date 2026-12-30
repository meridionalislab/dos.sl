"""read the raw write times after a leap day, a copy and a later append."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT

COMMANDS = b"""@echo off
time 12:34:12
date 2-29-2000
echo hi>stamp.txt
echo before>grow.txt
md first
time 08:04:32
date 3-1-2004
copy stamp.txt late.txt
echo x>new.txt
echo after>>grow.txt
echo commands complete
""".replace(b'\n', b'\r\n')


def entries(image):
    def word(offset):
        return struct.unpack_from('<H', image, offset)[0]

    sector = word(11)
    root = sector * (word(14) + image[16] * word(22))
    data = root + ((word(17) * 32 + sector - 1) // sector) * sector
    names = {image[p:p + 11]: p for p in range(root, root + word(17) * 32, 32)}
    first = data + (word(names[b'FIRST      '] + 26) - 2) * image[13] * sector
    names.update({b'.': first, b'..': first + 32})
    return {key: (word(p + 24), word(p + 22)) for key, p in names.items()}


def exercise(folder):
    disk = folder / 'source.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'], input=COMMANDS, check=True)
    for port in (('reference', *reference.PORTS) if compare else reference.PORTS):
        files = reference.boot(folder, disk, port)
        if files.get('LATE.TXT') != b'hi\r\n' or files.get('GROW.TXT') != b'before\r\nafter\r\n':
            raise RuntimeError(f'{port} failed the copy or append')
        stamps = entries((folder / f'{port}.img').read_bytes())
        if stamps[b'STAMP   TXT'] != stamps[b'LATE    TXT']:
            raise RuntimeError(f'{port} COPY changed the original timestamp')
        for name in (b'STAMP   TXT', b'FIRST      ', b'.', b'..', b'GROW    TXT', b'NEW     TXT'):
            # the fat low five bits count even seconds. allow a timer tick
            # below the requested time and up to four seconds of guest work.
            if name in (b'NEW     TXT', b'GROW    TXT'):
                date, time = 24 * 512 + 3 * 32 + 1, 8 * 2048 + 4 * 32 + 16
            else:
                date, time = 20 * 512 + 2 * 32 + 29, 12 * 2048 + 34 * 32 + 6
            actual_date, actual_time = stamps[name]
            if actual_date != date or not -1 <= actual_time - time <= 2:
                raise RuntimeError(f'{port} {name} has {stamps[name]}, expected near {(date, time)}')
        print(f'{port} preserved the FAT copy time and stamped files, directories and appends')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
