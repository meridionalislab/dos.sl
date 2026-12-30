"""verify keyboard input and the resulting text mode video memory"""

import json
from pathlib import Path
import socket
import subprocess
import tempfile
import time

from images import ROOT, guest_ram


def monitor(channel, command, **options):
    channel.write(json.dumps(dict(execute=command, arguments=options)).encode() + b'\n')
    channel.flush()
    while True:
        reply = json.loads(channel.readline())
        if 'error' in reply:
            raise RuntimeError(reply['error'])
        if 'return' in reply:
            return reply['return']


def wait_for(predicate):
    deadline = time.monotonic() + 10
    while not predicate():
        if time.monotonic() >= deadline:
            raise RuntimeError('timeout waiting for the console')
        time.sleep(0.02)


def keyboard(work, variant):
    debug, qmp, screen = (work / f for f in ('debug', 'qmp', 'screen'))
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-initrd', ROOT / 'bin/disk.img',
            '-display', 'none', '-serial', 'none', '-monitor', 'none', '-vga', 'std',
            '-nic', 'none', '-no-reboot', '-debugcon', f'file:{debug}',
            '-qmp', f'unix:{qmp},server=on,wait=off']
    with subprocess.Popen(args) as guest:
        try:
            wait_for(lambda: debug.exists() and debug.read_bytes().endswith(b'A>'))
            with socket.socket(socket.AF_UNIX) as link:
                link.settimeout(5)
                link.connect(str(qmp))
                with link.makefile('rwb') as channel:
                    if 'QMP' not in json.loads(channel.readline()):
                        raise RuntimeError('missing qmp greeting')
                    monitor(channel, 'qmp_capabilities')
                    for key in ('c', 'l', 's', 'ret', 'v', 'e', 'r', 'ret'):
                        monitor(channel, 'send-key', keys=[dict(type='qcode', data=key)], **{'hold-time': 10})
                        time.sleep(0.04)
                    wait_for(lambda: debug.read_bytes().endswith(b'MS-DOS Version 4.00\r\nA>'))
                    monitor(channel, 'stop')
                    monitor(channel, 'pmemsave', val=0xb8000, size=4000, filename=str(screen))
                    monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.terminate()
                guest.wait(timeout=5)
    cells = screen.read_bytes()[::2]
    rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
    expected = [b'A>ver', b'', b'MS-DOS Version 4.00', b'A>'] + [b''] * 21
    if rows != expected:
        raise RuntimeError(f'{variant} unexpected screen {rows}')
    print(f'{variant} passed ps2 input and vga text')


if __name__ == '__main__':
    for target in ('assembly', 'native'):
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin') as folder:
            keyboard(Path(folder), target)
