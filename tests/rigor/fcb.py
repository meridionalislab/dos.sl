"""boot a real mode record client and inspect the resulting volume"""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from fat import ROOT
from images import boot, client_bytes


def exercise(work, variant, width, size, sectors):
    disk = work / 'test.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(width),
                    '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    for name, data in [('FCB.COM', client_bytes('fcb')), ('SEED.BIN', b'ABCDEFGHIJ'),
                       ('TEST1.DAT', b'1'), ('TEST2.DAT', b'2'), ('LOCKED.DAT', b'locked'),
                       ('AUTOEXEC.BAT', b'@ECHO Startup\r\n')]:
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)
    subprocess.run(['mattrib', '-i', disk, '+r', '::LOCKED.DAT'], check=True)
    subprocess.run(['mmd', '-i', disk, '::SUB'], check=True)
    volume = boot(work, disk, [(b'fcb', b'FCB passed\r\n')], variant)
    sector = struct.unpack_from('<H', volume, 11)[0]
    start = sector * struct.unpack_from('<H', volume, 14)[0]
    stride = sector * struct.unpack_from('<H', volume, 22)[0]
    if volume[start:start + stride] != volume[start + stride:start + 2 * stride]:
        raise RuntimeError('fat mirrors differ')
    disk.write_bytes(volume)
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    for name, expected in [('SEED.BIN', b'ABCDEFGHIJ'), ('LOCKED.DAT', b'locked'),
                           ('RESULT.BIN', b'ABCDEFGH'), ('SUB/LOCAL.DAT', bytes(635) + b'12345')]:
        if subprocess.check_output(['mtype', '-i', disk, '::' + name]) != expected:
            raise RuntimeError(f'unexpected contents in {name}')
    listing = subprocess.check_output(['mdir', '-a', '-b', '-i', disk, '::'])
    for name in (b'TEST1', b'TEST2', b'SECRET', b'OUTPUT'):
        if name in listing:
            raise RuntimeError(f'unexpected file in {listing!r}')
    print(f'{variant} FCB services passed on FAT{width} with {sectors} sector(s) per cluster')


def records(folder):
    disk = folder / 'source.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    payload = bytes(range(256)) * 8
    batch = b'@echo off\r\nrecords>report.txt\r\necho commands complete\r\n'
    for name, data in [('INPUT.DAT', payload), ('RECORDS.COM', client(folder, 'records')),
                       ('AUTOEXEC.BAT', batch)]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    # 12 records in the source, 11 returned from position one. the final
    # input record is partial. truncate to four, then write record 14.
    expected = struct.pack('<BBHBHHBBBHHBHBBBHB', 0, 0, 12, 3, 11, 12, 0, 0, 0,
                           12, 12 * 173, 0, 4 * 173, 0, 0, 0, 15 * 173, 0)
    for port in (('reference', *reference.PORTS) if compare else reference.PORTS):
        files = reference.boot(folder, disk, port)
        report = files.get('REPORT.TXT')
        if report != expected:
            raise RuntimeError(f'{port} unexpected FCB result {report!r}, expected {expected!r}')
        data = files.get('DEST.DAT', b'')
        if data[:4 * 173] != payload[173:5 * 173] or data[14 * 173:] != payload[173:346]:
            raise RuntimeError(f'{port} failed the cross-cluster FCB write')
        # original dos can expose old cluster data in the gap. both ports
        # deliberately initialize it regardless of allocation history.
        if port != 'reference' and any(data[4 * 173:14 * 173]):
            raise RuntimeError(f'{port} did not clear the gap before the random write')
        if files.get('INPUT.DAT') != payload:
            raise RuntimeError(f'{port} changed the FCB source')
        print(f'{port} passed cross-cluster FCB transfers and truncation')


def main():
    (ROOT / 'bin').mkdir(exist_ok=True)
    for port in reference.PORTS:
        for layout in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
            with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='fcb-') as name:
                exercise(Path(name), port, *layout)
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='records-') as name:
        records(Path(name))


if __name__ == '__main__':
    main()
