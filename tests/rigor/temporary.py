"""compare 5ah results while allowing dos and the ports to sample different ticks."""

from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import reference
from dos_services import client


def verify(folder, disk, variant):
    files = reference.boot(folder, disk, variant)
    output = files['TEMP.OUT']
    created = {}
    prefixes = (b'\\', b'\\', b'a:\\', b'a:\\', b'tmp\\', b'tmp\\', b'tmp/', b'.\\',
                b'absent\\', b'z:\\', b'tmp', b'tmp', b'tmp', b'tmp')
    status = (32, 32, 32, 33, 34, 36, 39, 32, 3, 3, 5, 5, 5, 5)
    for i, (prefix, code) in enumerate(zip(prefixes, status)):
        name, sep, rest = output[2:].partition(b'\0')
        if not sep or output[:2] != bytes([i >= 8, code]) or not name.startswith(prefix):
            raise RuntimeError(f'{variant} temporary case {i} got {output[:2]!r} and {name!r}')
        output = rest
        leaf = name[len(prefix):]
        if i >= 10:
            if leaf:
                raise RuntimeError(f'{variant} wrote a name for rejected attributes')
            continue
        if not re.fullmatch(b'112F[0-9A-F]{4}', leaf) or not (38 <= int(leaf[4:6], 16) < 60
                                                          and int(leaf[6:], 16) < 100):
            raise RuntimeError(f'{variant} invalid ReadTime hex digits {leaf!r}')
        if i < 8:
            target = ('TMP/' if prefix.startswith(b'tmp') else '') + leaf.decode()
            created[target] = bytes([65 + i])
    actual = {k: v for k, v in files.items() if re.fullmatch(r'(TMP/)?[0-9A-F]{8}', k)}
    if output or len(created) != 8 or created != actual:
        raise RuntimeError(f'{variant} duplicate, lost or overwritten temporary file {actual!r}')


def exercise(folder):
    disk = folder / 'source.img'
    variants = reference.PORTS
    if reference.REFERENCE.is_file():
        variants = ('reference', *variants)
        shutil.copyfile(reference.REFERENCE, disk)
    else:
        subprocess.run(['mkfs.fat', '--invariant', '-C', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['mmd', '-i', disk, '::TMP'], check=True)
    for name, data in [('TEMP.COM', client(folder, 'tempfile')),
                       ('AUTOEXEC.BAT', b'@echo off\r\ntemp>temp.out\r\necho commands complete\r\n')]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    for variant in variants:
        verify(folder, disk, variant)
    print(f"14 temporary file calls passed on {', '.join(variants)}")


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
