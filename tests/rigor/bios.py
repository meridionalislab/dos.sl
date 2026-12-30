"""compare the bios client and a video and keyboard report in qemu."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT, client_bytes


def main():
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin') as tmp:
        folder = Path(tmp)
        disk = folder / 'input.img'
        compare = reference.REFERENCE.is_file()
        shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
        batch = (b'@echo off\r\nbios.com>bios.txt\r\nvideo.com>video.bin\r\n'
                 b'echo commands complete\r\n')
        for name, data in [('BIOS.COM', client_bytes('bios')), ('VIDEO.COM', client_bytes('video')),
                           ('AUTOEXEC.BAT', batch)]:
            subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
        # cursor, attribute-preserving writes, mode, page, scroll and clear,
        # followed by the inserted key and the non-destructive read flags.
        expected = struct.pack('<5H2B10HB4H', 0x0406, 0x0809, 0x1e42, 0x1e41, 0x5003,
                               2, 2, 0x2000, 0x080c,
                               0x1e42, 0x3120, 0x1e41, 0x1e42, 0x1e41, 0x2720, 0x1e41, 0x1e41,
                               0, 0x3062, 0, 0x3062, 64)
        ports = ('native', 'assembly')
        for port in (('reference', *ports) if compare else ports):
            files = reference.boot(folder, disk, port)
            if files.get('BIOS.TXT') != b'BIOS passed\r\n':
                raise RuntimeError(f"{port} BIOS client returned {files.get('BIOS.TXT')!r}")
            report = files.get('VIDEO.BIN', b'')
            if report != expected:
                raise RuntimeError(f'{port} video report {report.hex()} expected {expected.hex()}')
            print(f'{port} BIOS client and video report passed')
        if not compare:
            print('original BIOS comparison skipped, reference image unavailable')


if __name__ == '__main__':
    main()
