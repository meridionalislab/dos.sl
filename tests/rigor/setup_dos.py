"""install dos onto disposable startup diskettes, then boot them via the bios."""

import json
from pathlib import Path
import socket
import subprocess
import tempfile
import time

import reference
from console import monitor
from system import HOME, put

STUB = b'Insert SELECT diskette in drive A:'
INVALID = b'Invalid parameters on SELECT command line'
WELCOME = b'Welcome to DOS 4.0 and the SELECT program.'
INTRO = b'Introduction'
WORK = b'Specify Function and Workspace'
COUNTRY = b'Select Country and Keyboard'
REVIEW = b'Review Selections'
WARNING = b'All data on diskette in drive B: will be lost.'
COMPLETE = b'Installation of MS-DOS 4.0 is complete.'
TOOLS = ('IO.SYS', 'MSDOS.SYS', 'COMMAND.COM', 'KEYB.COM', 'KEYBOARD.SYS', 'COUNTRY.SYS',
         'FORMAT.COM', 'SYS.COM', 'DISKCOPY.COM', 'DRIVER.SYS', 'MODE.COM', 'NLSFUNC.EXE',
         'RAMDRIVE.SYS', 'REPLACE.EXE', 'SHARE.EXE')
FILES = (*TOOLS, 'SELECT.DAT', 'SELECT.HLP')
OPTIONS = [(WELCOME, 'ret'), (INTRO, 'ret')]
DEFAULT = [*OPTIONS, (WORK, 'ret'), (COUNTRY, 'ret'), (REVIEW, 'ret')]


def read(disk, name):
    return subprocess.check_output(['mtype', '-i', disk, '::' + name])


def keys(events):
    pending = list(events)

    def feed(channel, rows):
        if pending and pending[0][0] in b'\n'.join(rows):
            _, key = pending.pop(0)
            monitor(channel, 'send-key', keys=[dict(type='qcode', data=key)], **{'hold-time': 15})

    return pending, feed


def source(folder, layout=(12, 1440, 1)):
    seed = folder / 'source.img'
    bits, size, sectors = layout
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                    seed, str(size)], check=True, stdout=subprocess.DEVNULL)
    for name in FILES:
        put(seed, name, (HOME / name).read_bytes())
    return seed


def session(folder, port, seed, commands, events=(), target=None):
    folder.mkdir()
    lines = ['@echo off']
    for command in commands:
        lines += [command, 'if errorlevel 1 echo ERRORLEVEL raised', 'echo.']
    lines += ['echo commands complete']
    put(seed, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
    pending, feed = keys(events)
    reference.boot(folder, seed, port, secondary=target, feed=feed)
    screen = (folder / 'screen').read_bytes()[::2]
    if pending or b'ERRORLEVEL raised' in screen:
        raise RuntimeError(f'{port} unexpected SELECT result {pending!r} {screen!r}')
    if (folder / f'{port}.img').read_bytes() != seed.read_bytes():
        raise RuntimeError(f'{port} modified the INSTALL diskette')
    return screen


def syntax(folder, original):
    for port in (('reference', *reference.PORTS) if original else reference.PORTS):
        disk = folder / 'seed.img'
        baseline = reference.REFERENCE if port == 'reference' else reference.ROOT / 'bin/disk.img'
        disk.write_bytes(baseline.read_bytes())
        if port == 'reference':
            for name in ('SELECT.COM', 'SELECT.EXE'):
                put(disk, name, (HOME / name).read_bytes())
        screen = session(folder / ('parse-' + port), port, disk,
                         ['select.exe', 'select.exe /?', 'select.exe fdisk', 'select.exe menu bad'])
        if screen.count(INVALID) != 4 or screen.count(b'Ctrl+Alt+Del to restart.') != 4:
            raise RuntimeError(f'{port} unexpected command line parsing {screen!r}')
        screen = session(folder / ('stub-' + port), port, disk, ['select'], [(STUB, 'ret')])
        if INVALID not in screen:
            raise RuntimeError(f'{port} stub failed to forward the empty command tail')
        screen = session(folder / ('escape-' + port), port, disk,
                         ['select.com menu'], [(STUB, 'esc')])
        if INVALID in screen or WELCOME in screen:
            raise RuntimeError(f'{port} stub ignored Esc')
        print(f'{port} passed the SELECT.COM prompt and SELECT.EXE diagnostics')


def cold_boot(folder, disk):
    # run the installed autoexec.bat without modifying either startup file.
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', '64M',
            '-display', 'none', '-serial', 'null', '-monitor', 'none', '-nic', 'none',
            '-no-reboot', '-boot', 'a', '-drive', f'if=floppy,index=0,file={disk},format=raw,snapshot=on',
            '-qmp', 'stdio']
    host, machine = socket.socketpair()
    with host, machine, subprocess.Popen(args, stdin=machine, stdout=machine) as guest:
        machine.close()
        host.settimeout(20)
        try:
            with host.makefile('rwb') as channel:
                if 'QMP' not in json.loads(channel.readline()):
                    raise RuntimeError('missing QMP greeting')
                monitor(channel, 'qmp_capabilities')
                deadline = time.monotonic() + 30
                screen = folder / 'bios'
                while True:
                    monitor(channel, 'pmemsave', val=0xb8000, size=4000, filename=str(screen))
                    rows = screen.read_bytes()[::2].rstrip()
                    if b'MS-DOS Version 4.00' in rows and rows.endswith(b'A>'):
                        break
                    if time.monotonic() >= deadline:
                        raise RuntimeError(f'{disk} failed to boot {rows!r}')
                    time.sleep(0.05)
                monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()


def scripts(work, locale):
    config = 'BREAK=ON\r\n'
    batch = '@ECHO OFF\r\nSET COMSPEC=A:\\COMMAND.COM\r\nVERIFY OFF\r\nVER\r\n'
    if locale != 1:
        code, name = [(44, 'UK'), (49, 'GR'), (33, 'FR')][locale - 2]
        config += f'COUNTRY={code},,COUNTRY.SYS\r\n'
        batch += f'KEYB {name},,KEYBOARD.SYS\r\n'
    config += ['FILES=8\r\n', 'BUFFERS=20\r\nFILES=20\r\n',
               'BUFFERS=25,8\r\nFCBS=20,8\r\nFILES=20\r\n'][work - 1]
    config += 'LASTDRIVE=E\r\nSHELL=A:\\COMMAND.COM /MSG /P /E:256\r\n'
    return {'CONFIG.SYS': config.encode(), 'AUTOEXEC.BAT': batch.encode()}


def install(folder, layout, size, work, locale):
    folder.mkdir()
    if size == 1440:
        media = folder / 'media'
        script = reference.ROOT / 'scripts/select-media.py'
        subprocess.run(['python3', script, media], check=True)
        disk, target = media / 'install.img', media / 'startup.img'
        if any(target.read_bytes()) or subprocess.run(['python3', script, media], capture_output=True).returncode == 0:
            raise RuntimeError('SELECT media preparation reused an existing destination')
        target.write_bytes((reference.ROOT / 'bin/disk.img').read_bytes())
    else:
        disk = source(folder, layout)
        target = folder / 'target.img'
        target.write_bytes(bytes(size * 1024))
    events = [(STUB, 'ret'), *OPTIONS, (WORK, str(work)), (f'Choice: [{work}]'.encode(), 'ret'),
              (COUNTRY, str(locale)), (f'Choice: [{locale}]'.encode(), 'ret'),
              (REVIEW, 'ret'), (WARNING, 'y')]
    expected = {name: (HOME / name).read_bytes() for name in TOOLS}
    expected.update(scripts(work, locale))
    for port in reference.PORTS:
        run = folder / port
        screen = session(run, port, disk, ['select menu'], events, target)
        if COMPLETE not in screen:
            raise RuntimeError(f'{port} incomplete setup {screen!r}')
        dest = run / f'{port}-b.img'
        subprocess.run(['fsck.fat', '-n', dest], check=True)
        for name, contents in expected.items():
            if read(dest, name) != contents:
                raise RuntimeError(f'{port} unexpected {name} on {size} KiB startup diskette')
        data = dest.read_bytes()
        stride = int.from_bytes(data[22:24], 'little') * 512
        root = 512 + 2 * stride
        if (data[510:512] != b'\x55\xaa' or data[512:512+stride] != data[512+stride:root]
                or data[root:root+12] != b'IO      SYS\x27' or data[root+32:root+44] != b'MSDOS   SYS\x27'
                or data[root+32*len(expected)]):
            raise RuntimeError(f'{port} wrong directory or FAT on startup diskette')
        if size in (1440, 720):
            cold_boot(run, dest)
        print(f'{port} installed {size} KiB from FAT{layout[0]}, workspace {work}, locale {locale}')


def safeguards(folder, port):
    folder.mkdir()
    seed = source(folder)
    target = folder / 'target.img'
    target.write_bytes((reference.ROOT / 'bin/disk.img').read_bytes())

    def keep(label, events, message, commands=('select.exe menu',)):
        run = folder / label
        screen = session(run, port, seed, commands, events, target)
        if message not in screen or (run / f'{port}-b.img').read_bytes() != target.read_bytes():
            raise RuntimeError(f'{port} failed {label} {screen!r}')

    keep('decline', [*DEFAULT, (WARNING, 'n')], WARNING)
    keep('help', [*OPTIONS, (WORK, 'f1'), (b'Balance DOS Function Help', 'ret'),
                  (WORK, 'f9'), (b'Key Assignments Help', 'ret'), (WORK, 'f3'),
                  (b'You have chosen to end SELECT.', 'f3')], b'You have chosen to end SELECT.')
    keep('alias', DEFAULT, b'Cannot format an ASSIGNed', ('assign b=a', 'select.exe menu'))
    put(seed, 'SELECT.HLP', b'\x34\x12' + bytes(6) + b'\xff\xff' + bytes(6))
    keep('bad-help', [*OPTIONS, (WORK, 'f1'), (b'Missing or unreadable SELECT.HLP', 'ret'),
                      (WORK, 'f3'), (b'You have chosen to end SELECT.', 'f3')], b'Missing or unreadable')
    put(seed, 'SELECT.DAT', b'\xff\x04\xff')
    keep('truncated', [], b'Missing or unreadable SELECT.DAT')
    put(seed, 'SELECT.DAT', b'\xff\xfeA' * 260)
    keep('overrun', [], b'Missing or unreadable SELECT.DAT')
    put(seed, 'SELECT.DAT', (HOME / 'SELECT.DAT').read_bytes())
    subprocess.run(['mdel', '-i', seed, '::KEYBOARD.SYS'], check=True)
    keep('no-keyboard', [*OPTIONS, (WORK, 'ret'), (COUNTRY, '2'), (b'Choice: [2]', 'ret'),
                         (REVIEW, 'ret'), (WARNING, 'y')], b'Cannot find System Files')
    damaged = bytearray(target.read_bytes())
    damaged[512 + 512 * int.from_bytes(damaged[22:24], 'little') + 6] ^= 1
    target.write_bytes(damaged)
    keep('bad-mirror', DEFAULT, b'Invalid disk/diskette media')
    print(f'{port} protected B through cancellation, help, aliases and malformed input')


def exercise(folder):
    syntax(folder, reference.REFERENCE.is_file() and all((HOME / f'SELECT.{s}').is_file() for s in ('COM', 'EXE')))
    if not all((HOME / name).is_file() for name in (*FILES, 'boot.bin')):
        print('Rebuild DOS and both ports for SELECT.DAT, SELECT.HLP and installation comparisons.')
        return
    for layout, size, work, locale in [((12, 1440, 1), 1440, 2, 1), ((12, 2880, 2), 720, 1, 2),
                                       ((16, 4096, 1), 1200, 3, 3), ((12, 1440, 1), 360, 2, 4)]:
        install(folder / str(size), layout, size, work, locale)
    for port in reference.PORTS:
        safeguards(folder / port, port)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
