"""verify com1 state through int 14h and direct 8086 port instructions."""
from pathlib import Path
import shutil
import struct
import tempfile

import reference
from dos_services import client
from system import put


def sample(line, divisor):
    return struct.pack('<HBHBBB', 0x60b0, line, divisor, 8, 0x60, 0xb0)


def report(line, divisor):
    return (sample(line, divisor) + b'\xb0\x60' + sample(3, 12) +
            b'\xb0\x60' + sample(2, 1047) +
            # unknown port, send, receive timeout and unsupported bios calls.
            struct.pack('<5H', 0x03aa, 0x6021, 0xe022, 0x0455, 0x0707) +
            sample(2, 1047) + bytes([0x61, 0x5a, 0x60, 0x71]))


def check(folder, commands):
    lines = ['@echo off', 'echo serial']
    outputs = {}
    for i, (command, line, divisor) in enumerate(commands):
        if command:
            lines.append(command + '>nul')
        lines.append(f'serial>state{i}')
        outputs[f'STATE{i}'] = report(line, divisor)
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    disk = folder / 'source.img'
    variants = list(reference.PORTS)
    if reference.REFERENCE.is_file():
        variants.insert(0, 'reference')
    probe = client(folder, 'serial')
    for variant in variants:
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else
                        reference.ROOT / 'bin/disk.img', disk)
        put(disk, 'CONFIG.SYS', b'FILES=80\r\nBUFFERS=80\r\n')
        put(disk, 'SERIAL.COM', probe)
        put(disk, 'AUTOEXEC.BAT', batch)
        result = reference.boot(folder, disk, variant)
        actual = {k: v for k, v in result.items() if k in outputs}
        failures = list(reference.differences(variant, outputs, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
        print(f'{variant} passed {len(commands)} COM1 status and loopback reports')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        # the second load must retain the previous bios initialization.
        check(Path(work), [('', 3, 48), ('', 2, 1047)])
