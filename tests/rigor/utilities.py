"""check utility writes and rejected paths on both fat widths"""

from pathlib import Path
import subprocess
import tempfile

import asm
import comp
import exe2bin


def exercise(folder, width, size, sectors):
    disk = asm.make_disk(folder, width, size, sectors)
    files = {'ONE.EXE': exe2bin.mz(exe2bin.BODY), 'NO': b'n',
             'PART.EXE': exe2bin.mz(b'xy', fixes=((0, 0), (1, 0))),
             'KEEP.BIN': b'original', 'BASE': b'1\r'}
    for name, data in files.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)

    # the second path prefix must never select a file on the current drive
    denied = b'Path not found - '
    refusals = [
        (br'attrib +r \z:seed.bin', denied + br'\Z:SEED.BIN' + b'\r\n'),
        (b'attrib +r a:z:seed.bin', denied + br'A:Z:SEED.BIN' + b'\r\n'),
        (b'attrib +r a:a:*.bin', denied + br'A:A:*.BIN' + b'\r\n'),
        (b'exe2bin part keep.bin<base', exe2bin.PROMPT + b'1\r' + exe2bin.BAD),
    ]
    accepted = [
        (b'exe2bin one', b''),
        (b'comp one.bin one.bin<no', comp.header('ONE.BIN', 'ONE.BIN') + comp.EOF + comp.OK + comp.MORE + b'n\r\n\r\n'),
        (b'attrib +r -a one.bin', b''),
        (b'attrib one.bin', b'       R     A:\\ONE.BIN\r\n'),
    ]
    for port in ('native', 'assembly'):
        if asm.run(folder, disk, refusals, port) != disk.read_bytes():
            raise RuntimeError(f'{port} changed a fat{width} volume after refusing an operation')
        destination = folder / f'{port}.img'
        destination.write_bytes(asm.run(folder, disk, accepted, port))
        asm.check_files(destination, {**files, 'ONE.BIN': exe2bin.BODY, 'SEED.BIN': asm.SEED})
        flags = subprocess.check_output(['mattrib', '-i', destination, '::ONE.BIN'])
        if b''.join(flags.split()[:-1]) != b'R':
            raise RuntimeError(f'{port} wrong attributes in {flags!r}')
    print(f'both ports preserved fat{width} on rejected utility inputs and converted and compared a file')


if __name__ == '__main__':
    for layout in [(12, 2880, 2), (16, 4096, 1)]:
        with tempfile.TemporaryDirectory() as work:
            exercise(Path(work), *layout)
