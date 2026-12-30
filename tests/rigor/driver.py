"""driver.sys startup, recommended geometry, mounted media and drive aliases."""
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import time

import reference
from dos_services import client
from join import fresh
from system import put, screen

DRIVER = reference.REFERENCE.parent / 'DRIVER.SYS'
ORIGINAL = DRIVER.is_file() and reference.REFERENCE.is_file()
LOADED = 'Loaded External Disk Driver for Drive '
CASES = (
    ('/D:0 /F:7', 7, 80, 1, 224, 240, 5, 9, 2),
    ('/D:0 /F:7 /S:18', 7, 80, 1, 224, 240, 9, 18, 2),
    ('/D:0 /F:0 /S:8 /T:40 /H:1', 0, 40, 1, 112, 254, 2, 8, 1),
    ('/D:0 /F:1 /C', 1, 80, 1, 224, 249, 7, 15, 2),
    ('/d:0', 2, 80, 2, 112, 249, 3, 9, 2),
    ('/D:0 /F:7 /T:79 /S:9 /H:1 /C', 7, 79, 1, 224, 249, 3, 9, 1),
    ('/D:0 /F:0', 0, 40, 2, 112, 253, 2, 9, 2),
    ('/D:0 /F:2 /H:1', 2, 80, 1, 112, 240, 3, 9, 1),
)
RANGE = 'Parameter value not in allowed range'
CHOICE = 'Parameter value not allowed'
MISSING = 'No drive specified'
FORMAT = 'Parse Error 9'
SWITCH = 'Invalid switch'
ERRORS = (
    ('/D:128', RANGE), ('/F:7', MISSING), ('/Q', SWITCH),
    ('/D', 'Required parameter missing'), ('/D:0 /D:0', SWITCH), ('/d:0 /F:4', CHOICE),
    ('/D:', FORMAT), ('/D:foo', FORMAT), ('/D:-1', FORMAT), ('/D:0 /C:1', FORMAT),
    ('/D 1', 'Required parameter missing'), ('/D:0 /S:100', RANGE),
    ('/D:0 /H:0', RANGE), ('/D:0 /T:1000', RANGE), ('/D:0/C/C', SWITCH),
    ('/D:0 /S:1 /S:1', SWITCH), ('/d:0 /N', SWITCH), ('/D:0 /F:9', CHOICE),
    ('/D:0 foo', 'Too many parameters'), ('/D:0 /F:0 /F:7', SWITCH),
    ('/D:0 /H:1 /H:2', SWITCH), ('/D=0', SWITCH), ('/D0', SWITCH), ('/C', MISSING),
)


def report(form, tracks, unit, root, code, stride, sectors, heads):
    # the /f:7 default has nine sectors per track. only the media
    # query sets bit 0 and obtains the actual 1.44 mb geometry.
    status = bytes.fromhex('031a0040433a0000400801000000010000021f0b02004008')
    header = struct.pack('<BHHB', form, 0, tracks, 0)

    def bpb(span, entries, total, media, fat, n, h):
        return struct.pack('<HBHBHHBHHHII', 512, span, 1, 2, entries, total, media, fat, n, h, 0, 0)
    return (status + b'\0' + header + bpb(unit, root, tracks*heads*sectors, code, stride, sectors, heads)
            + b'\1' + header + bpb(1, 224, 2880, 240, 9, 18, 2))


def mount(folder, variant, lines, batch=(), second=None):
    disk = folder / 'primary.img'
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        put(disk, 'DRIVER.SYS', DRIVER.read_bytes())
        if any('ramdrive.sys' in line.lower() for line in lines):
            put(disk, 'RAMDRIVE.SYS', DRIVER.with_name('RAMDRIVE.SYS').read_bytes())
    else:
        fresh(disk)
    put(disk, 'SCAN.COM', client(folder, 'driver'))
    if second is not None:
        put(disk, 'CHAIN.COM', client(folder, 'drive_chain'))
    put(disk, 'CONFIG.SYS', ('LASTDRIVE=Z\r\n' + '\r\n'.join(lines) + '\r\n').encode())
    put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(['@echo off', *batch, 'echo commands complete'])+'\r\n').encode())
    previous = None
    retry = 0.0

    def feed(channel, rows):
        # the reference bios requests a disk swap on letter changes.
        # the same two private floppies remain inserted throughout.
        nonlocal previous, retry
        active = [row for row in rows if row]
        if not active or not active[-1].endswith(b'press any key when ready'):
            return
        # A prompt can be visible before DOS starts accepting keys.
        # Retry only while that same prompt is still on the last line.
        now = time.monotonic()
        if active != previous or now >= retry:
            reference.monitor(channel, 'send-key', keys=[{'type': 'qcode', 'data': 'spc'}])
            previous = active
            retry = now + 1

    return reference.boot(folder, disk, variant, secondary=second, feed=feed)


def check_messages(folder, variant, expected):
    rows = [line.decode('cp437') for line in screen(folder)[:-2]]
    if rows[-len(expected):] != expected:
        raise RuntimeError(f'{variant} expected {expected!r}, got {rows!r}')


def verify_chain(actual, variant, headers):
    chain = bytearray([len(headers), 26])
    for i, attr in enumerate(headers):
        chain.extend(struct.pack('<BBHHB', i, int(i == 1), 0x4000, attr, 2 if i < 2 else 1))
    chain.extend(struct.pack('<I', 0xffff))
    if actual != chain:
        raise RuntimeError(f'{variant} incorrect DPB or CDS chain {actual.hex()}')


def capacity(variant):
    # the twenty-fifth additional driver cannot claim a twenty-seventh letter.
    config = ['device=driver.sys /d:0 /f:7 /s:18'] * 25
    lines = ['chain>status', r'echo late>z:\letter', 'assign z=b', r'echo last>z:\last', 'assign']
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        result = mount(folder, variant, config, lines, fresh(folder / 'b.img'))
        verify_chain(result['STATUS'], variant, [0x0842] * 2 + [0x0840] * 24)
        if b'Too many block devices' not in screen(folder):
            raise RuntimeError(f'{variant} did not reject the excess device')
        if result.get('LETTER') != b'late\r\n' or 'LAST' in result:
            raise RuntimeError(f'{variant} lost the last drive or failed to remap Z to B')
        other = folder / (variant + '-b.img')
        if subprocess.check_output(['mtype', '-i', other, '::LAST']) != b'last\r\n':
            raise RuntimeError(f'{variant} failed to persist a write through Z')
    print(f'{variant} passed the 26-drive list and rejected an excess block device')


def mixed(variant):
    # the system assigns letters in config.sys order. two ram drives
    # are interleaved with two aliases for a and one for b.
    config = ['device=driver.sys /d:0 /f:7 /s:18', 'device=ramdrive.sys 128 /e',
              'device=driver.sys /d:1 /f:7 /s:18', 'device=ramdrive.sys 64 /e',
              'device=driver.sys /d:0 /f:7 /s:18']
    lines = ['chain>status', r'echo alpha>c:\ca', r'echo bravo>e:\eb',
             r'echo delta>d:\rd', r'echo foxtrot>f:\rf',
             r'type d:\rd>copyd', r'type f:\rf>copyf', r'type g:\ca>copyg',
             r'type b:\eb>copye', 'assign g=d', r'type g:\rd>mapped', 'assign',
             r'md c:\test', r'cd c:\test']
    if variant != 'reference':
        # a second letter must not remove the working directory on c.
        lines.append('rd test')
    lines.extend(['echo nested>c:here', 'echo outer>g:there'])
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        result = mount(folder, variant, config, lines, fresh(folder / 'b.img'))
        expected = {'CA': b'alpha\r\n', 'COPYG': b'alpha\r\n', 'COPYE': b'bravo\r\n',
                    'COPYD': b'delta\r\n', 'COPYF': b'foxtrot\r\n', 'MAPPED': b'delta\r\n',
                    'TEST/HERE': b'nested\r\n', 'THERE': b'outer\r\n'}
        for key, value in expected.items():
            if result.get(key) != value:
                raise RuntimeError(f'{variant} {key} returned {result.get(key)!r}')
        if {'EB', 'RD', 'RF'} & result.keys():
            raise RuntimeError(f'{variant} leaked another drive into A')
        other = folder / (variant + '-b.img')
        if subprocess.check_output(['mtype', '-i', other, '::EB']) != b'bravo\r\n':
            raise RuntimeError(f'{variant} failed to persist an alias for B')
        # the two original units share a header. external and ram
        # devices have distinct attributes and one unit per header.
        headers = [0x0842, 0x0842, 0x0840, 0x0800, 0x0840, 0x0800, 0x0840]
        verify_chain(result['STATUS'], variant, headers)
    print(f'{variant} passed mixed external drives, ASSIGN and RAM disks')


def exercise(variant):
    for options, *values in CASES:
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            result = mount(folder, variant, ['device=a:\\driver.sys '+options], ['scan>state'])
            expected = report(*values)
            if result.get('STATE') != expected:
                raise RuntimeError(f"{variant} {options} expected {expected.hex()}, got {result.get('STATE', b'').hex()}")
    print(f'{variant} matched {len(CASES)} DRIVER.SYS geometry and register reports')
    for i in range(0, len(ERRORS), 6):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            options = ERRORS[i:i+6]
            lines = ['DEVICE=DRIVER.SYS '+arg for arg, _ in options]
            expected = []
            for line, (_, message) in enumerate(options, 2):
                expected.extend([message, f'Error in CONFIG.SYS line {line}'])
            mount(folder, variant, lines + ['device=driver.sys /d:0/f:7/c'])
            check_messages(folder, variant, expected + [LOADED+'C'])
    print(f'{variant} matched {len(ERRORS)} DRIVER.SYS parser diagnostics')


if __name__ == '__main__':
    for port in (('reference', *reference.PORTS) if ORIGINAL else reference.PORTS):
        exercise(port)
        mixed(port)
        capacity(port)
