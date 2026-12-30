"""check round trips on the primary ata master across both kernels"""

from pathlib import Path
import subprocess
import tempfile

from images import ROOT, receive, guest_ram


def run(volume, variant, commands, *, persistent=True):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-display', 'none', '-serial', 'stdio',
            '-drive', f'if=ide,index=0,file={volume},format=raw',
            '-monitor', 'none', '-nic', 'none', '-no-reboot']
    if persistent:
        args += ['-append', 'dos-pio']
    else:
        args += ['-initrd', ROOT / 'bin/disk.img']
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for line, expected in commands:
                guest.stdin.write(line + b'\r')
                guest.stdin.flush()
                actual = receive(guest, b'\r\nA>')
                if actual != line + b'\r\n' + expected + b'A>':
                    raise RuntimeError(f'{variant} returned {actual!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)


def verify(disk, name, expected):
    result = subprocess.check_output(['mtype', '-i', disk, '::' + name])
    if result != expected:
        raise RuntimeError(f'wrong content in {name}')
    subprocess.run(['fsck.fat', '-n', disk], check=True, stdout=subprocess.DEVNULL)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        volume = Path(work) / 'disk.img'
        base = (ROOT / 'bin/disk.img').read_bytes()
        volume.write_bytes(base)
        for variant in ('native', 'assembly'):
            run(volume, variant, [(b'echo transient>log.txt', b'')], persistent=False)
            if volume.read_bytes() != base:
                raise RuntimeError('private boot wrote to an unrelated disk')
        run(volume, 'native', [(b'echo first>log.txt', b'')])
        verify(volume, 'LOG.TXT', b'first\r\n')
        run(volume, 'assembly', [(b'type log.txt', b'first\r\n'),
                                 (b'echo second>>log.txt', b''), (b'ren log.txt saved.txt', b'')])
        verify(volume, 'SAVED.TXT', b'first\r\nsecond\r\n')
        saved = volume.read_bytes()
        run(volume, 'native', [(b'type saved.txt', b'first\r\nsecond\r\n')])
        if volume.read_bytes() != saved:
            raise RuntimeError('read changed the disk')
        print('both ports preserve private boots and share a persistent ata volume')
