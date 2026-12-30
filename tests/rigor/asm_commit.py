"""check dos commit errors against a failed ata write and a successful retry"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import persist
from images import ROOT, client_bytes


def exercise(folder, variant='assembly'):
    volume = folder / 'ata.img'
    fault = folder / 'fault.conf'
    fault.write_text('[inject-error]\nevent = "write_aio"\nerrno = "5"\nonce = "on"\n')
    for argument in (b'8', b'A'):
        shutil.copyfile(ROOT / 'bin/disk.img', volume)
        subprocess.run(['mcopy', '-i', volume, '-', '::CHECK.COM'], check=True,
                       input=client_bytes('commit'))
        commands = [(b'echo hello|find "hello"', b'hello\r\n'),
                    (b'check ' + argument, b'E3\r\n'), (b'if errorlevel 30 echo high', b''),
                    (b'if errorlevel 29 echo fault', b'fault\r\n')]
        persist.run(f'blkdebug:{fault}:{volume},werror=report', variant, commands)
        persist.verify(volume, 'FAULT.TXT', b'data')
    print(f'{variant} returned error 29 for 68h and 6Ah and retried with the other alias')
    # fail the second mirror after the first write has reached the device
    # deletion restores both entries to their values before the failed commit
    writes = '[inject-error]\nevent = "write_aio"\nsector = "10"\n'
    flush = ('[set-state]\nevent = "write_aio"\nnew_state = "2"\n'
             '[inject-error]\nevent = "flush_to_disk"\nstate = "2"\n')
    for stage, rule in [('write', writes), ('flush', flush)]:
        shutil.copyfile(ROOT / 'bin/disk.img', volume)
        fault.write_text(rule + 'errno = "5"\nonce = "on"\n')
        persist.run(f'blkdebug:{fault}:{volume},werror=report', variant,
                    [(b'echo hello>try.txt', b'E3\r\n'), (b'del try.txt', b'')])
        data = volume.read_bytes()
        if data[512:5120] != data[5120:9728]:
            raise RuntimeError(f'{variant} skipped the first mirror after a failed {stage}')
        if b'TRY     TXT' in data[0x2600:0x4200]:
            raise RuntimeError(f'{variant} missed deletion after a failed {stage}')
        subprocess.run(['fsck.fat', '-n', volume], check=True)
        print(f'{variant} repaired both mirrors after the failed {stage} was reversed')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
