"""compare subst, independent current directories and guest access with dos 4."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import images
import reference
from dos_services import client

ORIGINAL = images.ROOT / 'bin/reference/SUBST.EXE'
COMPARE = ORIGINAL.is_file() and reference.REFERENCE.is_file()
ROOT = b'C: => A:\\\r\n'
CASES = (
    ('subst', 0, b'', b''),
    ('subst /?', 1, b'', b'Invalid switch - /?'),
    ('subst /d', 1, b'', b'Invalid parameter - /d'),
    ('subst D', 1, b'', b'Invalid parameter - D'),
    ('subst c:', 1, b'', b'Invalid parameter - c:'),
    ('subst 0: .', 1, b'', b'Invalid parameter - 0:'),
    ('subst e: /d', 1, b'', b'Invalid parameter - e:'),
    ('subst c: a:', 1, b'', b'Invalid parameter - a:'),
    ('subst C: nul', 1, b'', b'Invalid parameter - nul'),
    ('subst c: AutoExec.Bat', 1, b'', b'Invalid parameter - AutoExec.Bat'),
    ('subst a: missing', 1, b'', b'Path not found - missing'),
    (r'subst e: z:\None', 1, b'', br'Path not found - z:\None'),
    ('subst a: .', 1, b'', b'Invalid parameter - a:'),
    ('subst f: .', 1, b'', b'Invalid parameter - f:'),
    ('subst d: /D /d', 1, b'', b'Invalid switch - /d'),
    ('subst d: /D .', 1, b'', b'Incorrect number of parameters - /D'),
    ('subst d: . extra', 1, b'', b'Incorrect number of parameters - extra'),
    ('subst d: ./xyz', 1, b'', b'Invalid switch - /xyz'),
    ('subst c: ..', 1, b'', b'Path not found - ..'),
    ('subst', 0, b'', b''),
)
MAPS = (
    ('subst e: A:\\', 0, b'', b''),
    ('SUBST c: "."', 0, b'', b''),
    ('subst', 0, ROOT + b'E: => A:\\\r\n', b''),
    ('subst C: .', 1, b'', b'Invalid parameter - C:'),
    ('subst b: C:\\', 1, b'', b'Invalid parameter - C:\\'),
    ('subst /d e:', 0, b'', b''),
    ('subst', 0, ROOT, b''),
    ('subst c:/d', 0, b'', b''),
    ('subst b:,A:\\', 0, b'', b''),
    ('subst', 0, b'B: => A:\\\r\n', b''),
    ('subst b: /d', 0, b'', b''),
    ('subst', 0, b'', b''),
)
BATCH = r'''@echo off
path a:\
subst z: nt\sub
subst c: a:\missing\..\nt
subst d: nt
subst>before
cd c:>first
c:\check.com>client
cd c:>current
cd d:>other
cd>phys
type c:one.txt>relative
type c:\one.txt>absolute
attrib c:one.txt>attrs
truename c:one.txt>full
tree d:\ /a>listing
dir d:\>folder
dir c:*.txt>matching
vol c:>volmsg
c:
cd>a:\shell
subst c: /d
if errorlevel 1 echo refused>a:\keep
echo default>local.txt
cd..
cd>a:\parent
cd..
cd>a:\boundary
cd\sub
a:
echo written>c:\saved.txt
md z:\new
copy c:\saved.txt z:\new\out.txt>copy.out
cd nt\sub
subst x: ..
cd\
subst>after
subst c: /d
subst d: /d
subst x: /d
subst z: /d
subst>cleared
subst c: nt
echo commands complete
'''
INITIAL = b'C: => A:\\NT\r\nD: => A:\\NT\r\nZ: => A:\\NT\\SUB\r\n'
EXPECTED = {
    'BEFORE': INITIAL, 'FIRST': b'C:\\\r\n', 'CLIENT': b'paths passed\r\n',
    'CURRENT': b'C:\\SUB\r\n', 'OTHER': b'D:\\\r\n', 'PHYS': b'A:\\\r\n',
    'RELATIVE': b'child', 'ABSOLUTE': b'root', 'SHELL': b'C:\\SUB\r\n',
    'PARENT': b'C:\\\r\n', 'BOUNDARY': b'C:\\\r\n', 'KEEP': b'refused\r\n',
    'FULL': b'\r\nA:\\NT\\SUB\\ONE.TXT\r\n', 'ATTRS': b'  A          C:\\SUB\\ONE.TXT\r\n',
    'NT/SUB/LOCAL.TXT': b'default\r\n', 'NT/SAVED.TXT': b'written\r\n',
    'NT/SUB/NEW/OUT.TXT': b'written\r\n', 'NT/SUB/GUEST.BIN': bytes.fromhex('0001021a80feff'),
    'AFTER': INITIAL.replace(b'Z:', b'X: => A:\\NT\r\nZ:'), 'CLEARED': b'',
    'SECRET': b'private', 'NT/ONE.TXT': b'root', 'NT/SUB/ONE.TXT': b'child',
}


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def exercise(folder, variant, width=12, kib=1440, sectors=1):
    disk = folder / 'start.img'
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        put(disk, 'SUBST.EXE', ORIGINAL.read_bytes())
    else:
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(width), '-s', str(sectors),
                        disk, str(kib)], check=True, stdout=subprocess.DEVNULL)
    put(disk, 'CONFIG.SYS', b'FILES=20\r\nlastdrive=z\r\n')
    put(disk, 'AUTOEXEC.BAT', BATCH.replace('\n', '\r\n').encode())
    subprocess.run(['mmd', '-i', disk, '::NT', '::NT/SUB'], check=True)
    for name in ('SECRET', 'NT/ONE.TXT', 'NT/SUB/ONE.TXT'):
        put(disk, name, EXPECTED[name])
    put(disk, 'NT/CHECK.COM', client(folder, 'subst'))
    actual = reference.boot(folder, disk, variant)
    found = {name: data for name, data in actual.items() if name in EXPECTED}
    failures = list(reference.differences(variant, EXPECTED, found))
    if not actual.get('LISTING', b'').endswith(b'D:\\\0\r\n\\---SUB\r\n'):
        failures.append(f'{variant} unexpected TREE output {actual.get("LISTING")!r}')
    for name, prefix in (('FOLDER', b'D:\\'), ('MATCHING', b'C:\\SUB')):
        listing = actual.get(name, b'')
        if b' Directory of  ' + prefix + b'\r\n' not in listing or b'ONE      TXT' not in listing:
            failures.append(f'{variant} unexpected DIR output {listing!r}')
    if b' Volume in drive C ' not in actual.get('VOLMSG', b''):
        failures.append(f'{variant} returned the physical volume letter')
    for name in ('LOCAL.TXT', 'SAVED.TXT', 'GUEST.BIN', 'NEW', 'OUT.TXT'):
        if name in actual:
            failures.append(f'{variant} unexpectedly wrote {name} to the volume root')
    if variant != 'reference' and 'SUBST.EXE' in actual:
        failures.append(f'{variant} received a guest SUBST executable')
    if failures:
        raise RuntimeError('\n'.join(failures))
    if variant != 'reference':
        # the alias is volatile. the physical files survive the next boot.
        saved = folder / f'{variant}.img'
        put(saved, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
        cases = [(b'subst', b''), (br'type nt\sub\new\out.txt', b'written\r\n'),
                 (b'subst c: nt', b''), (br'type c:\sub\local.txt', b'default\r\n'),
                 (b'cd c:', b'C:\\\r\n')]
        if images.boot(folder, saved, cases, variant) != saved.read_bytes():
            raise RuntimeError(f'{variant} changed the disk during read-only alias checks')
    print(f'{variant} passed SUBST shell and guest checks on FAT{width} with {sectors} sectors per cluster')


if __name__ == '__main__':
    for group in (CASES, MAPS):
        with tempfile.TemporaryDirectory() as work:
            reference.utility_cases(Path(work), 'subst', group, original=COMPARE)
    if COMPARE:
        with tempfile.TemporaryDirectory() as work:
            exercise(Path(work), 'reference')
    else:
        print('SUBST original comparison skipped. Rebuild the reference system to enable it.')
    for port in reference.PORTS:
        for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
            with tempfile.TemporaryDirectory() as work:
                exercise(Path(work), port, *geometry)
    print(f'both ports passed {len(CASES) + len(MAPS)} SUBST command and level checks')
