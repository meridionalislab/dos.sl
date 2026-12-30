"""compare the files left by the same startup batch on three systems"""

import json
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

from console import monitor
from images import ROOT, SEED, guest_ram

REFERENCE = ROOT / 'bin/reference/reference.img'
PORTS = ('native', 'assembly')
AUTOEXEC = r'''@echo off
echo stale contents must be truncated>words.txt
echo one>words.txt
echo Second Line>>words.txt
echo.>>words.txt
ver>ver.txt
vol>vol.txt
cd>root.txt
copy words.txt alias.txt>copy.txt
ren alias.txt saved.txt
type saved.txt>type.txt
del delete.me
copy empty.dat zero.dat>empty.txt
copy seed.bin clone.bin>binary.txt
type stop.txt>stop.out
hello>hello.txt
if errorlevel 1 echo failed>>hello.txt
readfile.exe>exe.txt
if errorlevel 1 echo failed>>exe.txt
code.com
if errorlevel 8 echo too high>level.txt
if errorlevel 7 echo matched>>level.txt
if errorlevel 6 echo lower>>level.txt
md test
cd test
cd>dir.txt
mkdir nested
chdir nested
cd>dir.txt
echo inner>inside.txt
cd ..
type nested\inside.txt>outside.txt
cd\
type test\outside.txt>rootread.txt
md test\temp
cd test\temp
cd>\temp.txt
cd\
rd test\temp
echo keep>keep.out
for %%i in () do echo %%i|sort>keep.out
echo keep>keep2.out
for %%i in () do echo %%i>keep2.out
echo keep>keep3.out
for %%i in (miss*.zzz) do echo %%i|sort>keep3.out
echo seed|for %%i in (one two) do echo %%i|find "z">>stages.out
prefix>prefix.out
column>tabs.out
column>moretabs.out
prefix>prefix.out
echo middle>middle.out
column>filecol.out
prefix>prefix.out
echo middle
column>concol.out
echo commands complete
'''


def prepare(disk):
    if not REFERENCE.is_file():
        raise SystemExit(f'run scripts/reference.py to create {REFERENCE}')
    shutil.copyfile(REFERENCE, disk)
    files = {
        'AUTOEXEC.BAT': AUTOEXEC.replace('\n', '\r\n').encode('ascii'),
        'DELETE.ME': b'delete me',
        'EMPTY.DAT': b'',
        'SEED.BIN': SEED,
        'STOP.TXT': b'abc\r\n\x1anot printed',
        # a carriage return resets the column even across program boundaries
        'PREFIX.COM': bytes.fromhex('ba 09 01 b4 09 cd 21 cd 20') + b'12345$',
        'COLUMN.COM': bytes.fromhex('ba 09 01 b4 09 cd 21 cd 20') + b'AB\t!\r\n$',
        # return seven with dos terminate
        'CODE.COM': bytes.fromhex('b8 07 4c cd 21'),
    }
    for name in ('HELLO.COM', 'README.TXT', 'READFILE.EXE'):
        files[name] = subprocess.check_output(['mtype', '-i', ROOT / 'bin/disk.img', '::' + name])
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def wait_prompt(channel, screen, variant, feed=None):
    if 'QMP' not in json.loads(channel.readline()):
        raise RuntimeError(f'{variant} missing qmp greeting')
    monitor(channel, 'qmp_capabilities')
    # wait for the prompt after the last command before inspecting the volume
    # long batches can make steady progress for more than 20 seconds when
    # several profiles share a host. bound both inactivity and total time.
    deadline = time.monotonic() + 120
    previous = None
    while True:
        monitor(channel, 'pmemsave', val=0xb8000, size=4000, filename=str(screen))
        cells = screen.read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
        if feed:
            feed(channel, rows)
        if [row for row in rows if row][-2:] == [b'commands complete', b'A>']:
            return
        now = time.monotonic()
        if cells != previous:
            previous = cells
            idle = now + 20
        if now >= min(deadline, idle):
            raise RuntimeError(f'{variant} batch did not finish, screen {rows!r}')
        time.sleep(0.05)


def boot(folder, source, variant, fixed=None, feed=None, secondary=None, *, reference_ram=None):
    disk = folder / f'{variant}.img'
    shutil.copyfile(source, disk)
    ram = reference_ram if reference_ram and variant == 'reference' else guest_ram(variant)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', ram,
            '-display', 'none', '-serial', 'null', '-monitor', 'none', '-qmp', 'stdio',
            '-nic', 'none', '-no-reboot']
    if variant == 'reference':
        args += ['-boot', 'a', '-drive', f'if=floppy,format=raw,file={disk}']
        if fixed is not None:
            args += ['-drive', f'if=ide,index=0,format=raw,file={fixed}']
    else:
        option = 'dos-pio' if secondary is None else 'dos-pio-pair'
        args += ['-kernel', ROOT / f'bin/{variant}.bin', '-append', option,
                 '-drive', f'if=ide,index=0,format=raw,file={disk}']
    if secondary is not None:
        second = folder / f'{variant}-b.img'
        shutil.copyfile(secondary, second)
        interface = 'floppy,index=1' if variant == 'reference' else 'ide,index=2'
        args += ['-drive', f'if={interface},format=raw,file={second}']
    host, machine = socket.socketpair()
    with host, machine, subprocess.Popen(args, stdin=machine, stdout=machine) as guest:
        machine.close()
        host.settimeout(20)
        try:
            with host.makefile('rwb') as channel:
                wait_prompt(channel, folder / 'screen', variant, feed)
                monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    tree = folder / variant
    tree.mkdir()
    subprocess.run(['mcopy', '-s', '-i', disk, '::/', tree], check=True)
    # include empty directories and distinguish them from empty files
    return {str(p.relative_to(tree)): None if p.is_dir() else p.read_bytes()
            for p in tree.rglob('*')}


def differences(variant, expected, actual):
    for name in sorted(expected.keys() - actual.keys()):
        yield f'{variant} missing {name}'
    for name in sorted(actual.keys() - expected.keys()):
        yield f'{variant} unexpected {name}'
    for name in sorted(expected.keys() & actual.keys()):
        want, got = expected[name], actual[name]
        if want == got:
            continue
        if want is None or got is None:
            yield f'{variant} expected {name} to be a {"directory" if want is None else "file"}'
            continue
        offset = next((i for i, (a, b) in enumerate(zip(want, got)) if a != b),
                      min(len(want), len(got)))
        yield (f'{variant} {name} differs at byte {offset}, '
               f'expected {want[offset:offset+48]!r} ({len(want)} bytes), '
               f'got {got[offset:offset+48]!r} ({len(got)} bytes)')


def utility_cases(folder, utility, cases, original=True, secondary=None):
    lines = ['@echo off', f'echo {utility} diagnostics']
    outputs = {}
    diagnostics = [f'{utility} diagnostics'.encode()]
    levels = bytearray()
    for i, (command, code, payload, error) in enumerate(cases):
        name = f'G{i}.OUT'
        lines.append(f'{command}>{name}')
        outputs[name] = payload
        if error:
            diagnostics.append(error)
        # check both bounds because errorlevel tests a lower limit
        for level in (code + 1, code):
            if 0 < level <= 255:
                lines.append(f'if errorlevel {level} echo {i}-{level}>>LEVELS')
                if level == code:
                    levels += f'{i}-{level}\r\n'.encode()
    outputs['LEVELS'] = bytes(levels)
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode('latin1')
    disk = folder / 'input.img'
    compare = original and REFERENCE.is_file()
    for variant in (('reference', *PORTS) if compare else PORTS):
        # exercise the ported commands on disks without their original com files
        shutil.copyfile(REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'], input=batch, check=True)
        actual = boot(folder, disk, variant, secondary=secondary)
        found = {name: data for name, data in actual.items() if name in outputs}
        failures = list(differences(variant, outputs, found))
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
        messages = [row for row in rows if row][-len(diagnostics)-2:-2]
        if messages != diagnostics:
            failures.append(f'{variant} unexpected {utility} diagnostics {messages!r}')
        if failures:
            raise RuntimeError('\n'.join(failures))


def exercise(folder):
    source = folder / 'input.img'
    prepare(source)
    expected = boot(folder, source, 'reference')
    # make sure the reference actually ran the clients and copied the payload
    checks = {'HELLO.TXT': b'Hello from a DOS program\r\n', 'EXE.TXT': expected['README.TXT'],
              'LEVEL.TXT': b'matched\r\nlower\r\n', 'CLONE.BIN': SEED, 'ROOTREAD.TXT': b'inner\r\n',
              'KEEP.OUT': b'keep\r\n', 'KEEP2.OUT': b'', 'KEEP3.OUT': b'keep\r\n',
              'STAGES.OUT': b'one\r\ntwo\r\n', 'PREFIX.OUT': b'12345',
              'TABS.OUT': b'AB !\r\n', 'MORETABS.OUT': b'AB      !\r\n',
              'FILECOL.OUT': b'AB !\r\n', 'CONCOL.OUT': b'AB      !\r\n'}
    for name, data in checks.items():
        if expected.get(name) != data:
            raise RuntimeError(f'MS-DOS 4.00 failed to produce the expected {name}')
    failures = []
    for variant in ('native', 'assembly'):
        actual = boot(folder, source, variant)
        failures.extend(differences(variant, expected, actual))
    if failures:
        raise SystemExit('\n'.join(failures))
    print(f'both ports match MS-DOS 4.00 on {len(AUTOEXEC.splitlines())} batch lines '
          f'and {len(expected)} files and directories')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
