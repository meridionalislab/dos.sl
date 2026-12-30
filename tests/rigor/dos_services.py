"""run independent dos service clients on disposable copies of one floppy."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT


def client(folder, name):
    target = folder / (name + '.com')
    source = Path(__file__).with_name(name + '.asm')
    subprocess.run(['nasm', '-f', 'bin', source, '-o', target], check=True)
    return target.read_bytes()


def exercise(folder):
    disk = folder / 'source.img'
    variants = ['native', 'assembly']
    if reference.REFERENCE.is_file():
        variants.insert(0, 'reference')
        reference.prepare(disk)
    else:
        shutil.copyfile(ROOT / 'bin/disk.img', disk)
    files = {
        'AUTOEXEC.BAT': (b'@echo off\r\nservice>status.out\r\ndrives>drive.out\r\n'
                         b'absolute>sector.out\r\necho commands complete\r\n'),
        'SERVICE.COM': client(folder, 'dos_services'),
        'ABSOLUTE.COM': client(folder, 'absolute'),
        'DRIVES.COM': client(folder, 'drives'),
    }
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    expected = {'STATUS.OUT': b'DOS services passed\r\n', 'DRIVE.OUT': b'Drive passed\r\n',
                'SECTOR.OUT': b'Sector transfers passed\r\n', 'ACTIONS.DAT': b'he'}
    before = disk.read_bytes()
    failures = []
    for variant in variants:
        actual = reference.boot(folder, disk, variant)
        after = (folder / f'{variant}.img').read_bytes()
        if before[:512] != after[:512] or before[-512:] != after[-512:]:
            failures.append(f'{variant} changed the boot sector or last sector')
        for name, data in expected.items():
            if actual.get(name) != data:
                failures.append(f'{variant} {name} expected {data!r}, got {actual.get(name)!r}')
    if failures:
        raise SystemExit('\n'.join(failures))
    print(f"DOS service clients passed on {', '.join(variants)}")


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
