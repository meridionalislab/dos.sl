"""us fdisk parsing and sector interchange on private, opt-in ide images."""

from contextlib import contextmanager
import hashlib
import json
from pathlib import Path
import socket
import struct
import subprocess
import tempfile
import time

import reference
from chkdsk import put
from images import ROOT, receive, guest_ram

ERRORS = [
    ('fdisk /?', 0, b'', b'Invalid switch -  /?'),
    ('fdisk /status', 0, b'', b'Invalid switch -  /status'),
    ('fdisk /mbr', 0, b'', b'Invalid switch -  /mbr'),
    ('fdisk 1', 0, b'', b'Invalid parameter'),
    ('fdisk /pri:2', 0, b'', b'Invalid parameter'),
    ('fdisk 1 1', 0, b'', b'Too many parameters - 1'),
    ('fdisk bad', 0, b'', b'Parameter format not correct -  bad'),
    ('fdisk 1 /pri', 0, b'', b'Required parameter missing - /pri'),
    ('fdisk 1 /pri:xyz', 0, b'', b'Parameter format not correct - /pri:xyz'),
    ('fdisk 0 /pri:1 /q', 0, b'', b'Parameter value not in allowed range -  0'),
    ('fdisk 1 /pri:4001', 0, b'', b'Parameter value not in allowed range - /pri:4001'),
    ('fdisk /q /bogus', 1, b'', b'Invalid switch - /bogus'),
    ('fdisk 1 /q', 1, b'', b'Invalid parameter'),
]
BOOT = '54b224b328044bf85a3759d3bb9db216ce5eafe045cd97f0829515ee2301efdc'
ABSENT = b'No fixed disks present.'
READ = b'Error reading fixed disk.'
WRITE = b'Error writing fixed disk.'
CREATE = 'fdisk 1 /pri:1 /ext:20 /log:8 /q'
APPEND = 'fdisk 1 /log:5 /q'
SECTOR = 512
MIB = 1024 * 1024


def blank(folder, size=32):
    disk = folder / 'fixed.img'
    with disk.open('wb') as f:
        f.truncate(size * MIB)
    return disk


def read(disk, lba):
    with disk.open('rb') as f:
        f.seek(lba * SECTOR)
        return f.read(SECTOR)


def raw(disk, lba, buf):
    with disk.open('r+b') as f:
        f.seek(lba * SECTOR)
        f.write(buf)


def digest(disk):
    total = hashlib.sha256()
    with disk.open('rb') as source:
        for chunk in iter(lambda: source.read(MIB), b''):
            total.update(chunk)
    return total.digest()


def machine(port, a, fixed, serial=False, pair=False, enable=True):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
            '-display', 'none', '-serial', 'stdio' if serial else 'null',
            '-monitor', 'none', '-nic', 'none', '-no-reboot']
    if port == 'reference':
        args += ['-boot', 'a', '-drive', f'if=floppy,index=0,file={a},format=raw']
    else:
        mode = 'dos-pio-pair' if pair else 'dos-pio'
        if fixed and enable:
            mode += '-fixed'
        args += ['-kernel', ROOT / f'bin/{port}.bin', '-append', mode,
                 '-drive', f'if=ide,index=0,file={a},format=raw']
        if pair:
            args += ['-drive', f'if=ide,index=2,file={a.parent}/b.img,format=raw']
    if fixed:
        index = 0 if port == 'reference' else 1
        args += ['-drive', f'if=ide,index={index},file={fixed},format=raw']
    return args


def command(folder, port, cmd, disk=None, level=0, message=None, *, enable=True):
    a = folder / 'a.img'
    master = reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img'
    a.write_bytes(master.read_bytes())
    # fdisk can reset the original text mode, leaving overlapping rows.
    # record the result in a separate file before advancing the cursor.
    lines = ['@echo off', f'{cmd}>RESULT.OUT', 'if errorlevel 2 echo high>>LEVELS',
             'if errorlevel 1 echo one>>LEVELS', 'echo done>>LEVELS',
             'echo.', 'echo.', 'echo.', 'echo.', 'echo commands complete']
    put(a, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
    args = machine(port, a, disk, enable=enable) + ['-qmp', 'stdio']
    screen = folder / 'screen'
    host, machine_socket = socket.socketpair()
    with host, machine_socket, subprocess.Popen(args, stdin=machine_socket, stdout=machine_socket) as guest:
        machine_socket.close()
        host.settimeout(20)
        try:
            with host.makefile('rwb') as channel:
                reference.wait_prompt(channel, screen, port)
                reference.monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()
    rows = screen.read_bytes()[::2]
    result = subprocess.check_output(['mtype', '-i', a, '::RESULT.OUT'])
    levels = subprocess.check_output(['mtype', '-i', a, '::LEVELS'])
    if result or levels != (b'one\r\n' if level else b'') + b'done\r\n':
        raise RuntimeError(f'{port} {cmd} returned {levels!r} with output {result!r}')
    if message and message not in rows:
        raise RuntimeError(f'{port} {cmd} missing {message!r} on screen')


def record(start, stop, kind=6, offset=63, active=0):
    head = 0 if kind == 5 else 1
    end = stop - 1
    return struct.pack('<8BII', active, head, 1 | (start >> 8) << 6, start & 255,
                       kind, 15, 63 | (end >> 8) << 6, end & 255,
                       offset, (stop - start) * 1008 - head * 63)


def verify(disk, lba, first, second=bytes(16)):
    sector = read(disk, lba)
    if lba == 0:
        if hashlib.sha256(sector[:446]).hexdigest() != BOOT:
            raise RuntimeError('wrong US 4.00 master bootstrap')
    elif sector[:446] != bytes(446):
        raise RuntimeError('nonzero code in extended boot record')
    if sector[446:] != first + second + bytes(32) + b'\x55\xaa':
        raise RuntimeError(f'partition mismatch at LBA {lba}, got {sector[446:].hex()}')
    return sector


def chain(folder, port, append_port):
    disk = blank(folder)
    # a distant sentinel is outside the partition table sectors and
    # outside the original utility's initial track sweep.
    raw(disk, 62000, b'K' * SECTOR)
    command(folder, port, CREATE, disk)
    primary = record(0, 3, active=128)
    extended = record(3, 44, 5, 3024)
    mbr = verify(disk, 0, primary, extended)
    verify(disk, 3024, record(3, 20))
    if read(disk, 63) != b'\xf6' * SECTOR or read(disk, 3087) != b'\xf6' * SECTOR:
        raise RuntimeError(f'{port} did not initialize partition boot sectors')
    command(folder, append_port, APPEND, disk)
    first = verify(disk, 3024, record(3, 20), record(20, 31, 5, 17136))
    last = verify(disk, 20160, record(20, 31))
    if read(disk, 0) != mbr or read(disk, 62000) != b'K' * SECTOR:
        raise RuntimeError(f'{append_port} changed the master or unrelated data while appending')
    return mbr, first, last


def unformatted(folder, port, disk):
    # boot the mbr via the bios with no kernel, floppy or guest files.
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
            '-boot', 'c', '-drive', f'if=ide,index=0,file={disk},format=raw,snapshot=on',
            '-display', 'none', '-serial', 'null', '-monitor', 'none', '-nic', 'none',
            '-no-reboot', '-qmp', 'stdio']
    with screen_reader(folder, port, args) as (_, wait_for):
        wait_for(b'Missing operating system')


@contextmanager
def screen_reader(folder, port, args):
    screen = folder / 'bios'
    host, machine_socket = socket.socketpair()
    with host, machine_socket, subprocess.Popen(args, stdin=machine_socket, stdout=machine_socket) as guest:
        machine_socket.close()
        host.settimeout(20)
        try:
            with host.makefile('rwb') as channel:
                if 'QMP' not in json.loads(channel.readline()):
                    raise RuntimeError(f'{port} missing QMP greeting')
                reference.monitor(channel, 'qmp_capabilities')

                def wait_for(*labels):
                    deadline = time.monotonic() + 20
                    while True:
                        reference.monitor(channel, 'pmemsave', val=0xb8000, size=4000, filename=str(screen))
                        rows = screen.read_bytes()[::2]
                        if all(label in rows for label in labels):
                            return rows
                        if time.monotonic() > deadline:
                            missing = [label for label in labels if label not in rows]
                            raise RuntimeError(f'{port} missing {missing!r} on FDISK screen {rows.rstrip()!r}')
                        time.sleep(0.05)

                yield channel, wait_for
                reference.monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()


def percentages(folder, port, mbr):
    a = folder / 'a.img'
    master = reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img'
    # CONVERT.C rounds at the truncated half and takes the remainder
    # from a 16-bit product. These disks expose each rule independently.
    for size, cylinders, expected in [(16, 11, b'36%'), (400, 656, b'80%')]:
        a.write_bytes(master.read_bytes())
        put(a, 'AUTOEXEC.BAT', b'@echo off\r\nfdisk\r\n')
        disk = blank(folder, size)
        raw(disk, 0, mbr[:446] + record(0, cylinders) + bytes(48) + b'\x55\xaa')
        args = machine(port, a, disk) + ['-qmp', 'stdio']
        with screen_reader(folder, port, args) as (channel, wait_for):
            wait_for(b'Enter choice')
            for key in ('4', 'ret'):
                reference.monitor(channel, 'send-key', keys=[dict(type='qcode', data=key)],
                                  **{'hold-time': 30})
                time.sleep(0.1)
            # The original can draw the footer before it fills the table.
            rows = wait_for(b'Press Esc to return to FDISK Options', b'PRI DOS', b'%')
            primary = [rows[i:i+80].split() for i in range(0, len(rows), 80)
                       if b'PRI DOS' in rows[i:i+80]]
            if len(primary) != 1 or primary[0][-1] != expected:
                raise RuntimeError(f'{port} expected {expected!r} in primary row, got {primary!r}')
        verify(disk, 0, record(0, cylinders))


def cases(folder, port):
    command(folder, port, 'fdisk', message=ABSENT)
    command(folder, port, 'fdisk 1 /pri:1 /q', level=1, message=ABSENT)
    disk = blank(folder, 16)
    command(folder, port, 'fdisk 2 /pri:2 /q', disk, 1, b'Invalid parameter')
    command(folder, port, 'fdisk 1 /ext:2 /log:1 /q', disk, 1)
    if read(disk, 0) != bytes(SECTOR):
        raise RuntimeError(f'{port} created an extended partition without a primary')
    command(folder, port, 'fdisk 1 /pri:4000 /q', disk)
    verify(disk, 0, record(0, 31, active=128))
    before = digest(disk)
    command(folder, port, 'fdisk /status', disk, 0, b'Invalid switch -  /status')
    command(folder, port, 'fdisk 1 /pri:3 /q', disk)
    if digest(disk) != before:
        raise RuntimeError(f'{port} changed an existing primary')
    # A request equal to the displayed capacity fills all 66 cylinders.
    # On a larger disk the same request uses the DOS 3.30 limit.
    for size, limit in [(33, 66), (64, 64)]:
        disk = blank(folder, size)
        command(folder, port, 'fdisk 1/pri:32/q', disk)
        verify(disk, 0, record(0, limit, active=128))
    unformatted(folder, port, disk)
    # the upper boundary requires both high bits of the packed chs sector.
    for size, limit in [(2, 3), (504, 1023)]:
        disk = blank(folder, size)
        command(folder, port, 'fdisk 1 /pri:4000 /q', disk)
        verify(disk, 0, record(0, limit, active=128))


def protected(folder, port):
    disk = blank(folder, 8)
    raw(disk, 0, b'not a partition table')
    before = digest(disk)
    command(folder, port, 'fdisk 1 /pri:1 /q', disk, 1, ABSENT, enable=False)
    command(folder, port, 'fdisk 1 /pri:1 /q', disk, 1, READ)
    if digest(disk) != before:
        raise RuntimeError(f'{port} failed the opt-in or foreign media guard')
    disk = blank(folder, 16)
    raw(disk, 63, b'preserve this boot record')
    before = digest(disk)
    command(folder, port, 'fdisk 1 /pri:2 /q', disk, 1, WRITE)
    if digest(disk) != before:
        raise RuntimeError(f'{port} overwrote a nonempty boot record')
    disk = blank(folder)
    command(folder, port, CREATE, disk)
    ebr = bytearray(read(disk, 3024))
    # a self-link cannot be interpreted as another free cylinder.
    ebr[462:478] = record(3, 20, 5, 0)
    raw(disk, 3024, ebr)
    before = digest(disk)
    command(folder, port, APPEND, disk, 1, READ)
    if digest(disk) != before:
        raise RuntimeError(f'{port} mutated a cyclic EBR chain')


def interactive(folder, port):
    a, b = folder / 'a.img', folder / 'b.img'
    disk = blank(folder, 16)
    a.write_bytes((ROOT / 'bin/disk.img').read_bytes())
    b.write_bytes(a.read_bytes())
    original = digest(a)
    choice = b'Enter choice: [1] '
    with subprocess.Popen(machine(port, a, disk, serial=True, pair=True),
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
        def send(key, suffix):
            guest.stdin.write(key)
            guest.stdin.flush()
            return receive(guest, suffix)

        try:
            receive(guest, b'A>')
            send(b'fdisk /q\r', choice)
            output = send(b'4\r', b'Press Esc to return to FDISK Options\r\n')
            if b'No partitions defined' not in output:
                raise RuntimeError(f'{port} incorrect empty table {output!r}')
            send(b'\x1b', choice)
            send(b'1\r', choice)
            send(b'1\r', b'[Y] ')
            send(b'\x1b', choice)
            if read(disk, 0) != bytes(512):
                raise RuntimeError(f'{port} ignored Esc during partition creation')
            send(b'1\r', choice)
            send(b'1\r', b'[Y] ')
            send(b'n\r', b'[15] ')
            send(b'3\r', choice)
            verify(disk, 0, record(0, 7))
            send(b'2\r', b'[1] ')
            send(b'1\r', choice)
            before = verify(disk, 0, record(0, 7, active=128))
            output = send(b'4\r', b'Press Esc to return to FDISK Options\r\n')
            if b'PRI DOS' not in output or b'23%' not in output or b'15 Mbytes' not in output:
                raise RuntimeError(f'{port} incorrect partition listing {output!r}')
            send(b'\x1b', choice)
            send(b'3\r', choice)
            send(b'1\r', b'[N] ')
            send(b'n\r', choice)
            if read(disk, 0) != before:
                raise RuntimeError(f'{port} ignored a declined deletion')
            send(b'\x1b', b'A>')
            if b'\r\nexisting\r\nA>' not in send(b'if errorlevel 2 echo existing\r', b'A>'):
                raise RuntimeError(f'{port} lost /Q status')
            send(b'fdisk\r', choice)
            send(b'3\r', choice)
            send(b'1\r', b'[N] ')
            send(b'y\r', choice)
            send(b'\x1b', b'A>')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    verify(disk, 0, bytes(16))
    if digest(a) != original or digest(b) != original:
        raise RuntimeError(f'{port} confused the fixed disk with a floppy')


def launcher(folder):
    disk = blank(folder)
    short = folder / 'short.img'
    short.write_bytes(bytes(1024))
    same = folder / 'same.img'
    same.hardlink_to(disk)
    for args in ([short], [folder], [disk, same], [disk, '--fixed', disk],
                 [disk, '--persist', short, same]):
        result = subprocess.run([ROOT / 'run.sh', 'native', '--fixed', *args],
                                capture_output=True, timeout=5)
        if result.returncode != 2:
            raise RuntimeError(f'launcher accepted invalid --fixed arguments {args!r}')


def exercise(folder):
    launcher(folder)
    reference.utility_cases(folder, 'fdisk', ERRORS)
    if reference.REFERENCE.is_file():
        cases(folder, 'reference')
        expected = chain(folder, 'reference', 'reference')
        percentages(folder, 'reference', expected[0])
    else:
        expected = None
        print('No original guest. Skipping US DOS 4.00 FDISK comparisons.')
    if not (ROOT / 'bin/reference/FDISK.EXE').is_file():
        print('No original MBR bootstrap. Skipping fixed image creation tests.')
        return
    for port in reference.PORTS:
        cases(folder, port)
        created = chain(folder, port, 'reference' if expected else port)
        if expected and (created != expected or chain(folder, 'reference', port) != expected):
            raise RuntimeError(f'{port} MBR or EBR mismatch on cold boot')
        protected(folder, port)
        interactive(folder, port)
        percentages(folder, port, created[0])
        print(f'{port} passed fixed disk opt-in, FDISK options, menus and partition chains')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
