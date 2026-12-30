"""check large volumes and sixteen bit relative control transfers"""

import subprocess
import tempfile
from pathlib import Path

from asm import make_disk, run


def exercise(folder):
    disk = make_disk(folder, 16, 4096, 1)
    # the unsigned encoding reaches offset nine thousand hex from a low ip
    for name, prefix, suffix in [('NEAR.COM', 'e9fd8e', 'b259b402cd21b20db402cd21b20ab402cd21cd20'),
                                 ('BACK.COM', 'e9fd8eb259b402cd21b20db402cd21b20ab402cd21cd20', 'e90071'),
                                 ('CALLS.COM', 'e8fd8ecd20', 'b259b402cd21b20db402cd21b20ab402cd21c3')]:
        program = bytes.fromhex(prefix).ljust(0x8f00, b'\0') + bytes.fromhex(suffix)
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=program, check=True)
    # the original processor pushes the decremented stack offset for both encodings
    # later processors including the qemu reference cpu push the initial offset
    check = bytes.fromhex('89 e3 83 eb 02 54 58 39 d8 75 19 ff f4 58 39 d8 75 12'
                          ' b2 59 b4 02 cd 21 b2 0d b4 02 cd 21 b2 0a b4 02 cd 21 cd 20')
    subprocess.run(['mcopy', '-i', disk, '-', '::PUSHSP.COM'], input=check, check=True)
    original = disk.read_bytes()
    for variant in ('native', 'assembly'):
        cases = [(b'rem read only', b''), (b'near', b'Y\r\n'), (b'calls', b'Y\r\n'), (b'back', b'Y\r\n'),
                 (b'pushsp', b'Y\r\n')]
        volume = run(folder, disk, cases, variant)
        if volume != original:
            first = next(i for i, pair in enumerate(zip(original, volume)) if pair[0] != pair[1])
            raise RuntimeError(f'{variant} changed disk byte {first:#x} on a read only boot')
        print(f'{variant} preserved all {len(volume)} bytes and passed near transfers and push sp')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
