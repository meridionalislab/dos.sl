"""cross both native call frame regions and resume at the saved file offsets."""

from pathlib import Path
import subprocess
import tempfile

import reference


def exercise(folder):
    disk = folder / 'source.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    files = {'AUTOEXEC.BAT': b'@echo off\r\ncall b1 arg1\r\necho commands complete\r\n'}
    for i in range(1, 31):
        text = f'call b{i+1} arg{i+1}\r\necho {i}-%1>>trace\r\n'.encode()
        # save maximum length parents on either side of the discontinuity.
        files[f'B{i}.BAT'] = text.ljust(65535, b'\x1a') if i in (13, 14, 28) else text
    for name, data in files.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)
    actual = reference.boot(folder, disk, 'native')
    expected = b''.join(f'{i}-arg{i}\r\n'.encode() for i in range(29, 0, -1))
    screen = (folder / 'screen').read_bytes()[::2]
    if actual.get('TRACE') != expected or screen.count(b'Insufficient memory') != 1:
        raise SystemExit(f'native CALL lost a frame or exceeded its limit {actual.get("TRACE")!r}')
    print('native CALL restored 29 batch frames and rejected the next call')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
