"""check dos console writes and keyboard input against the text buffer"""

from contextlib import contextmanager
import json
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

from console import ROOT, monitor, wait_for
from images import guest_ram

ESC = b'\x1b['
REFERENCE = ROOT / 'bin/reference'
CONFIG = b'REM console\r\n\tDevice = a:\\BIN\\ansi.sys /X /L\r\n'
SCREEN = (
    ESC + b'2J' + ESC + b'1;31;44mR' + ESC + b'5;32mG' + ESC + b'7mI' +
    ESC + b'8mH' + ESC + b'4mU' + ESC + b'mZ' +
    ESC + b'3;4Habc' + ESC + b'2D' + ESC + b'33;45m' + ESC + b'K' + ESC + b'm' +
    ESC + b'5;4fQ' + ESC + b's' + ESC + b'A' + ESC + b'3CX' +
    ESC + b'B+' + ESC + b'uS' +
    ESC + b'=7l' + ESC + b'7;80H12' + ESC + b'=7h3W' +
    ESC + b'10;6H' + ESC + b'6n'
)
KEYS = (ESC + b'2J' + ESC + b'0;59;"ver";13p' + ESC + b'0;80;"echo legacy";13p' +
        ESC + b'224;80;"echo down";13p' +
        ESC + b'"x";"old"p' + ESC + b'120;\'echo new\';13p' +
        ESC + b'121;"deleted"p' + ESC + b'121p')


def probe(data, reply=b''):
    # split the first escape between fast output and a handle write
    code = bytearray(b'\xb0\x1b\xcd\x29\xbb\x01\x00\xb9')
    code.extend((len(data) - 1).to_bytes(2, 'little'))
    code.extend(b'\xba\x00\x00\xb4\x40\xcd\x21')
    if reply:
        # check status and consume the cursor report without echo
        for op, expected in [(11, 255)] + [(7, c) for c in reply]:
            code.extend(bytes([0xb4, op, 0xcd, 0x21, 0x3c, expected, 0x74, 2, 0xcd, 0x20]))
        code.extend(b'\xb2!\xb4\x02\xcd\x21')
    code.extend(b'\xcd\x20')
    code[11:13] = (256 + len(code)).to_bytes(2, 'little')
    return bytes(code) + data[1:]


@contextmanager
def boot(folder, payload, config, reference=False):
    disk, debug = folder / 'test.img', folder / 'debug'
    debug.unlink(missing_ok=True)
    shutil.copyfile(REFERENCE / 'reference.img' if reference else ROOT / 'bin/disk.img', disk)
    files = {'AUTOEXEC.BAT': b'@echo off\r\nprobe\r\n', 'PROBE.COM': payload}
    if config is not None:
        files['CONFIG.SYS'] = config
    if reference:
        subprocess.run(['mmd', '-i', disk, '::BIN'], check=True)
        files['BIN/ANSI.SYS'] = (REFERENCE / 'ANSI.SYS').read_bytes()
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram('reference' if reference else 'native'),
            '-display', 'none', '-serial', 'none', '-monitor', 'none', '-qmp', 'stdio',
            '-nic', 'none', '-no-reboot', '-debugcon', f'file:{debug}']
    if reference:
        args += ['-boot', 'a', '-drive', f'if=floppy,format=raw,file={disk}']
    else:
        args += ['-kernel', ROOT / 'bin/native.bin', '-initrd', disk]
    host, machine = socket.socketpair()
    with host, machine, subprocess.Popen(args, stdin=machine, stdout=machine) as guest:
        machine.close()
        host.settimeout(5)
        try:
            with host.makefile('rwb') as channel:
                if 'QMP' not in json.loads(channel.readline()):
                    raise RuntimeError('missing qmp greeting')
                monitor(channel, 'qmp_capabilities')
                if not reference:
                    wait_for(lambda: debug.exists() and debug.read_bytes().endswith(b'A>'))
                yield channel, debug
                monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()


def screen(channel, folder):
    path = folder / 'screen'
    monitor(channel, 'pmemsave', val=0xb8000, size=4000, filename=str(path))
    return path.read_bytes()


def send(channel, key):
    monitor(channel, 'send-key', keys=[dict(type='qcode', data=key)], **{'hold-time': 10})
    time.sleep(0.06)


def display(folder, reference):
    with boot(folder, probe(SCREEN, ESC + b'10;06R\r'), CONFIG, reference) as (channel, debug):
        wait_for(lambda: b'!A>' in screen(channel, folder)[::2])
        result = screen(channel, folder)
        if not reference and not debug.read_bytes().endswith(SCREEN + b'!A>'):
            raise RuntimeError(f'unexpected transcript {debug.read_bytes()!r}')
        return result


def compare(actual, expected):
    for i in range(0, len(expected), 2):
        if actual[i:i+2] != expected[i:i+2]:
            raise RuntimeError(f'cell {i//2} differs '
                               f'{actual[i:i+2]!r} expected {expected[i:i+2]!r}')


def modes(folder, reference):
    for columns, mode in [(40, ESC + b'=1h'), (80, ESC + b'=0h' + ESC + b'=3l')]:
        data = mode + ESC + b'31;44m' + ESC + b'25;80H*' + ESC + b'6n'
        with boot(folder, probe(data, ESC + b'25;01R\r'), CONFIG, reference) as (channel, _):
            wait_for(lambda: b'*!A>' in screen(channel, folder)[::2])
            expected = (b' \x07' * (24 * columns - 1) + b'*\x14!\x14A\x14>\x14' +
                        (b' \x07' if columns == 40 else b' \x14') * (columns - 3))
            compare(screen(channel, folder), expected)
            # the vga character clock and row stride must agree
            pixels = folder / 'display.ppm'
            monitor(channel, 'screendump', filename=str(pixels))
            dimensions = pixels.read_bytes().splitlines()[1]
            if dimensions != (b'640 400' if columns == 40 else b'720 400'):
                raise RuntimeError(f'unexpected vga dimensions {dimensions!r}')


def keyboard(folder, reference):
    with boot(folder, probe(KEYS), CONFIG, reference) as (channel, _):
        wait_for(lambda: screen(channel, folder)[::2].startswith(b'A>'))
        for key, result in [('f1', b'MS-DOS Version 4.00'), ('down', b'echo down'),
                            ('x', b'echo new'), ('y', b'A>y')]:
            send(channel, key)
            wait_for(lambda: result in screen(channel, folder)[::2])


def fallback(folder):
    plain = ESC + b'2J' + ESC + b'31mRAW'
    ignored = (b'REM DEVICE=ANSI.SYS\nDEVICE=XANSI.SYS\r\nDEVICE=ANSI.SYSX\r'
               b'DEVICE=ANSI.SYS /Y\r\n\x1aDEVICE=ANSI.SYS')
    for config in (None, ignored):
        with boot(folder, probe(plain), config) as (channel, debug):
            if not debug.read_bytes().endswith(plain + b'A>'):
                raise RuntimeError('missing unfiltered output')
            wait_for(lambda: plain + b'A>' in screen(channel, folder)[::2])
    # a failed oversized definition must leave the following key intact
    excess = ESC + b'120;"' + b'A' * 255 + b'"p'
    for config, command, expected in [(b'DEVICE=ANSI.SYS', ESC + b'1q', b'down'),
                                      (CONFIG, ESC + b'0q', b'legacy'),
                                      (b'DEVICE=ANSI.SYS /k/x', b'', b'legacy')]:
        with boot(folder, probe(KEYS + excess + command), config) as (channel, debug):
            send(channel, 'x')
            wait_for(lambda: debug.read_bytes().endswith(b'echo new\r\nnew\r\nA>'))
            send(channel, 'down')
            wait_for(lambda: debug.read_bytes().endswith(b'\r\n' + expected + b'\r\nA>'))


def exercise(folder):
    fallback(folder)
    expected = bytearray(b' \x07' * 2000)
    expected[:12] = b'R\x1cG\x9aI\xf8H\x88U\x89Z\x07'
    expected[326:480] = b'a\x07' + b' \x56' * 76
    for cell, value in [(247, b'X'), (323, b'QS'), (328, b'+'), (559, b'3'), (560, b'W'),
                        (725, b'!A>')]:
        expected[2*cell:2*cell+2*len(value):2] = value
    for reference in (False, True):
        if reference and not all((REFERENCE / name).is_file()
                                 for name in ('reference.img', 'ANSI.SYS')):
            continue
        compare(display(folder, reference), expected)
        modes(folder, reference)
        keyboard(folder, reference)
        source = 'dos reference' if reference else 'native'
        print(f'{source} passed ansi cursor colour erase mode and keyboard checks')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
