"""compare join and cross-volume access on two disposable fat images."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import images
import reference
from dos_services import client

COMPARE = reference.REFERENCE.is_file() and (images.ROOT / 'bin/reference/JOIN.EXE').is_file()
CASES = (
    ('join', 0, b'', b''),
    ('join /?', 1, b'', b'Invalid switch - /?'),
    ('join /d', 1, b'', b'Invalid parameter - /d'),
    ('join e:', 1, b'', b'Invalid parameter - e:'),
    ('join E', 1, b'', b'Invalid parameter - E'),
    ('join b: /d', 1, b'', b'Invalid parameter - /d'),
    ('join z: /d', 1, b'', b'Invalid parameter - z:'),
    ('join c: mnt', 1, b'', b'Invalid parameter - c:'),
    ('join a: mnt', 1, b'', b'Invalid parameter - a:'),
    ('join b: .', 1, b'', b'Invalid parameter - .'),
    ('join b: B:\\NT', 1, b'', b'Invalid parameter - B:\\NT'),
    ('join b: z:\\nt', 1, b'', b'Invalid parameter - z:\\nt'),
    ('join b: /D /D', 1, b'', b'Invalid switch - /D'),
    ('join b: /D mnt', 1, b'', b'Too many parameters - /D'),
    ('join /D e:', 1, b'', b'Invalid parameter - /D'),
    ('join D: nt x', 1, b'', b'Too many parameters - x'),
    ('join b: nt/xx', 1, b'', b'Invalid switch - /xx'),
    ('join b: autoexec.bat', 1, b'', b'Invalid parameter - autoexec.bat'),
    ('join', 0, b'', b''),
)
MAPS = (
    ('join b: new', 0, b'', b''),
    ('join', 0, b'B: => A:\\NEW\r\n', b''),
    ('join b: more', 1, b'', b'Invalid parameter - b:'),
    ('subst b: .', 1, b'', b'Invalid parameter - b:'),
    ('join b: /D', 0, b'', b''),
    ('join b: new', 0, b'', b''),
    ('join /d B:', 0, b'', b''),
    ('join b: \\new\\', 1, b'', b'Invalid parameter - \\new\\'),
    ('join b: new\\nested', 0, b'', b''),
    ('join', 0, b'B: => A:\\NEW\\NESTED\r\n', b''),
    ('join b:/d', 0, b'', b''),
    ('subst b: new', 0, b'', b''),
    ('join b: mount', 1, b'', b'Invalid parameter - b:'),
    ('subst b: /d', 0, b'', b''),
    ('join', 0, b'', b''),
)
BATCH = r'''@echo off
path a:\
type b:\hello.txt>direct
assign b=a
type b:\host.txt>assigned
assign
join b: full
if errorlevel 1 echo refused>blocked
md mnt
subst d: b:\doc
subst c: a:\mnt
join b: a:\mnt
type d:child.txt>kept
type c:hello.txt>early
subst c: /d
join>mapping
cd b:
cd a:>start
type mnt\hello.txt>mounted
truename mnt\hello.txt>physical
type b:hello.txt>hidden
subst c: a:\mnt
type c:\hello.txt>alias
subst c: /d
a:\check.com>a:\client
cd>a:\current
type child.txt>a:\relative
echo second disk>local.txt
cd..
cd>a:\mountdir
cd..
cd>root
md mnt\new
copy host.txt mnt\new\copy.txt>copied
copy mnt\hello.txt back.txt>reverse
copy big.bin mnt\new\big.bin>large
copy mnt\new\big.bin second.bin>return
join b: /d
join>removed
type d:child.txt>stays
subst d: /d
type b:\new\copy.txt>unmount
subst c: b:\doc
type c:child.txt>third
subst c: /d
join b: mnt
join>again
echo commands complete
'''
PAYLOAD = bytes(range(256)) * 37 + b'end'
MAP = b'B: => A:\\MNT\r\n'
EXPECTED = {
    'EARLY': b'slave', 'KEPT': b'child', 'STAYS': b'child',
    'DIRECT': b'slave', 'ASSIGNED': b'host', 'BLOCKED': b'refused\r\n',
    'HIDDEN': b'', 'MAPPING': MAP, 'START': b'A:\\\r\n', 'MOUNTED': b'slave',
    'PHYSICAL': b'\r\nB:\\HELLO.TXT\r\n', 'ALIAS': b'slave',
    'CLIENT': b'paths passed\r\n', 'CURRENT': b'A:\\MNT\\DOC\r\n',
    'RELATIVE': b'child', 'MOUNTDIR': b'A:\\MNT\r\n', 'ROOT': b'A:\\\r\n',
    'BACK.TXT': b'slave', 'SECOND.BIN': PAYLOAD, 'REMOVED': b'',
    'UNMOUNT': b'host', 'THIRD': b'child', 'AGAIN': MAP, 'FULL/KEPT': b'stay',
    'HOST.TXT': b'host', 'MNT': None,
}
FILES_B = {
    'HELLO.TXT': b'slave', 'DOC/CHILD.TXT': b'child', 'DOC/OTHER.TXT': b'second',
    'DOC/GUEST.BIN': bytes.fromhex('0001021a80feff'), 'DOC/LOCAL.TXT': b'second disk\r\n',
    'NEW/COPY.TXT': b'host', 'NEW/BIG.BIN': PAYLOAD,
}


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def fresh(disk, width=12, kib=1440, sectors=1):
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(width), '-s', str(sectors),
                    disk, str(kib)], check=True, stdout=subprocess.DEVNULL)
    return disk


def exercise(folder, variant, width=12, kib=1440, sectors=1):
    a = folder / 'primary.img'
    b = fresh(folder / 'second.img', width, kib, sectors)
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, a)
    else:
        fresh(a)
    put(a, 'AUTOEXEC.BAT', BATCH.replace('\n', '\r\n').encode())
    put(a, 'CHECK.COM', client(folder, 'join'))
    put(a, 'HOST.TXT', b'host')
    put(a, 'BIG.BIN', PAYLOAD)
    subprocess.run(['mmd', '-i', a, '::FULL'], check=True)
    put(a, 'FULL/KEPT', b'stay')
    subprocess.run(['mmd', '-i', b, '::DOC'], check=True)
    for name in ('HELLO.TXT', 'DOC/CHILD.TXT', 'DOC/OTHER.TXT'):
        put(b, name, FILES_B[name])
    actual = reference.boot(folder, a, variant, secondary=b)
    found = {name: data for name, data in actual.items() if name in EXPECTED or name.startswith('MNT/')}
    failures = list(reference.differences(variant, EXPECTED, found))
    if variant != 'reference' and 'JOIN.EXE' in actual:
        failures.append(f'{variant} received a guest JOIN executable')
    second = folder / f'{variant}-b.img'
    subprocess.run(['fsck.fat', '-n', second], check=True)
    for name, expected in FILES_B.items():
        data = subprocess.run(['mtype', '-i', second, '::' + name], capture_output=True)
        if data.returncode or data.stdout != expected:
            failures.append(f'{variant} wrong secondary file {name}')
    if failures:
        raise RuntimeError('\n'.join(failures))
    if variant != 'reference':
        reboot = folder / 'reboot'
        reboot.mkdir()
        primary = folder / f'{variant}.img'
        put(primary, 'AUTOEXEC.BAT', b'@echo off\r\njoin>status\r\ntype b:\\doc\\local.txt>saved\r\necho commands complete\r\n')
        check = reference.boot(reboot, primary, variant, secondary=second)
        if check.get('STATUS') != b'' or check.get('SAVED') != FILES_B['DOC/LOCAL.TXT']:
            raise RuntimeError(f'{variant} failed to unmount at reboot or persist B')
    print(f'{variant} passed JOIN and cross-volume I/O on FAT{width} with {sectors} sectors per cluster')


def reverse(folder, variant):
    # execute on b so the original dos command processor can still read
    # its batch and load join.exe after a becomes a mounted directory.
    a = folder / 'primary.img'
    b = fresh(folder / 'second.img')
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, a)
        put(b, 'JOIN.EXE', (images.ROOT / 'bin/reference/JOIN.EXE').read_bytes())
    else:
        fresh(a)
    put(a, 'AUTOEXEC.BAT', b'@echo off\r\nb:\r\ngo\r\n')
    put(a, 'HOST.TXT', b'host')
    put(b, 'GO.BAT', b'@echo off\r\njoin a: b:\\via\r\njoin>status\r\ntype via\\host.txt>copy\r\n'
        b'join a: /d\r\na:\r\ntype b:\\copy>back\r\ntype b:\\status>mapping\r\necho commands complete\r\n')
    files = reference.boot(folder, a, variant, secondary=b)
    if files.get('BACK') != b'host' or files.get('MAPPING') != b'A: => B:\\VIA\r\n':
        raise RuntimeError(f'{variant} failed to mount A on B')
    subprocess.run(['fsck.fat', '-n', folder / f'{variant}-b.img'], check=True)


def unavailable(folder, variant, damaged):
    a = fresh(folder / 'primary.img')
    b = None
    if damaged:
        b = fresh(folder / 'second.img')
        data = bytearray(b.read_bytes())
        table = int.from_bytes(data[14:16], 'little') * 512
        stride = int.from_bytes(data[22:24], 'little') * 512
        data[table + stride + 2] ^= 1
        b.write_bytes(data)
    put(a, 'AUTOEXEC.BAT', b'@echo off\r\njoin b: mnt\r\nif errorlevel 1 echo safe>result\r\n'
        b'join>status\r\necho commands complete\r\n')
    files = reference.boot(folder, a, variant, secondary=b)
    if files.get('RESULT') != b'safe\r\n' or files.get('STATUS') != b'' or 'MNT' in files:
        raise RuntimeError(f'{variant} accepted an unavailable secondary volume')
    if damaged and (folder / f'{variant}-b.img').read_bytes() != data:
        raise RuntimeError(f'{variant} wrote to the secondary volume with inconsistent FATs')


if __name__ == '__main__':
    for group in (CASES, MAPS):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            reference.utility_cases(folder, 'join', group, original=COMPARE,
                                    secondary=fresh(folder / 'second.img'))
    if COMPARE:
        with tempfile.TemporaryDirectory() as work:
            exercise(Path(work), 'reference')
    else:
        print('JOIN original comparison skipped. Rebuild the reference system to enable it.')
    for variant in (('reference', *reference.PORTS) if COMPARE else reference.PORTS):
        with tempfile.TemporaryDirectory() as work:
            reverse(Path(work), variant)
    for port in reference.PORTS:
        for damaged in (False, True):
            with tempfile.TemporaryDirectory() as work:
                unavailable(Path(work), port, damaged)
        for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
            with tempfile.TemporaryDirectory() as work:
                exercise(Path(work), port, *geometry)
    print(f'both ports passed {len(CASES) + len(MAPS)} JOIN command and level checks')
