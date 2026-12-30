"""reject out-of-range modules and missing workspace before starting dos."""

from pathlib import Path
import subprocess
import tempfile

from images import ROOT, guest_ram, receive


def reject(port, ram, *options):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', ram,
            '-kernel', ROOT / f'bin/{port}.bin', '-nic', 'none', '-display', 'none',
            '-serial', 'stdio', '-monitor', 'none', '-no-reboot', *options]
    with subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as guest:
        try:
            if receive(guest, b'\r\n') != b'E1\r\n':
                raise RuntimeError(f'{port} accepted an invalid handoff with {ram} RAM')
        finally:
            guest.terminate()
            guest.wait(timeout=5)


def exercise(folder):
    disk = folder / 'module.img'
    for port in ('native', 'assembly'):
        for size in (511, 4194305):
            with disk.open('wb') as module:
                module.truncate(size)
            reject(port, guest_ram(port), '-initrd', disk)
    # the low assembly wrapper can still run when ram is too small for
    # either the primary shadow or the workspace required for two drives.
    disk.write_bytes((ROOT / 'bin/disk.img').read_bytes())
    reject('assembly', '28M', '-initrd', disk)
    second = folder / 'second.img'
    second.write_bytes(disk.read_bytes())
    reject('assembly', '47M', '-append', 'dos-pio-pair',
           '-drive', f'if=ide,index=0,file={disk},format=raw',
           '-drive', f'if=ide,index=2,file={second},format=raw')
    print('both ports rejected invalid modules and the low wrapper rejected insufficient RAM')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
