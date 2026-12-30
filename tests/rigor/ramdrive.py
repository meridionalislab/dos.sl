"""check ibm and microsoft dos 4.00 ramdrive on disposable boot images."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import images
import reference
from dos_services import client
from join import fresh, put, PAYLOAD

DRIVER = images.ROOT / 'bin/reference/RAMDRIVE.SYS'
ORIGINAL = DRIVER.is_file() and reference.REFERENCE.is_file()
VARIANTS = ('reference', *reference.PORTS) if ORIGINAL else reference.PORTS
HEADER = 'Microsoft RAMDrive version 2.12 virtual disk '
# kib, sector bytes, root entries after alignment, sectors per allocation
# unit, fat sectors and usable units from the dos 4.00 guest.
DEFAULT = (64, 512, 64, 1, 1, 122)
SMALL = (16, 512, 16, 1, 1, 29)
TINY = (128, 128, 12, 1, 12, 1008)
SECOND = (256, 512, 64, 1, 2, 505)
CASES = (
    ('', DEFAULT),
    ('128 128 9', TINY),
    ('96 256 15/e', (96, 256, 16, 1, 3, 378)),
    ('65552 512 1024', SMALL),
    ('4096 512 1024 /E', (4096, 512, 1024, 2, 12, 4057)),
    ('512', (512, 512, 64, 1, 3, 1016)),
    # with one fat sector, the last of 340 physical units has no full
    # fat12 entry. the original guest reports 339 available clusters.
    ('173 /E', (173, 512, 64, 1, 1, 339)),
)


def report(drive, geometry, count=3, last=5):
    kb, width, entries, span, stride, free = geometry
    sectors = kb * 1024 // width
    root = 1 + stride
    data = root + entries * 32 // width
    total = (sectors - data) // span
    status = struct.pack('<BB5H', count, last, span, free, width, total, 1)
    dpb = struct.pack('<BBHBBHB5HBH', drive-1, 0, width, span-1,
                      span.bit_length()-1, 1, 1, entries, data, total+1, stride, root, 248, free)
    boot = b'\xeb\x1d\x90RDV 1.20' + struct.pack(
        '<HBHBHHB4HB', width, span, 1, 1, entries, sectors, 248,
        stride, 1, 1, 0, width.bit_length()-2) + b'\xeb\xfe' + b'A' * 95
    fat = b'\xf8\xff\xff' + bytes(13)
    label = b'MS-RAMDRIVE\x08' + bytes(10) + struct.pack('<HH', 0xc000, 0x0ac9) + bytes(6)
    return status + dpb + boot + fat + label


def init(folder, variant, config, commands):
    disk = folder / 'primary.img'
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        put(disk, 'RAMDRIVE.SYS', DRIVER.read_bytes())
    else:
        fresh(disk)
    put(disk, 'CONFIG.SYS', (config + '\n').replace('\n', '\r\n').encode())
    batch = '@echo off\n' + commands + '\necho commands complete\n'
    put(disk, 'AUTOEXEC.BAT', batch.replace('\n', '\r\n').encode())
    put(disk, 'CHECK.COM', client(folder, 'ramdrive'))
    return disk


def verify(variant, actual, expected):
    found = {name: data for name, data in actual.items() if name in expected}
    failures = list(reference.differences(variant, expected, found))
    if variant != 'reference' and 'RAMDRIVE.SYS' in actual:
        failures.append(f'{variant} used the original driver')
    if failures:
        raise RuntimeError('\n'.join(failures))


def details(letter, geometry):
    kb, width, entries, span, _, _ = geometry
    return [HEADER + letter + ':', f'    Disk size: {kb}k', f'    Sector size: {width} bytes',
            f'    Allocation unit: {span} sectors', f'    Directory entries: {entries}']


def messages(folder, variant, expected):
    cells = (folder / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip().decode('cp437') for i in range(0, 2000, 80)]
    lines = [text for text in rows if text]
    matches = [i for i, text in enumerate(lines) if text.startswith(HEADER)]
    if not matches or lines[matches[0]:-2] != expected:
        raise RuntimeError(f'{variant} expected {expected!r}, found {lines!r}')


def geometry_case(folder, variant, options, geometry):
    config = '  dEvIcE = A:\\RamDrive.Sys ' + options
    disk = init(folder, variant, config, 'check c>probe\ncheck m>ceiling')
    b = fresh(folder / 'other.img')
    actual = reference.boot(folder, disk, variant, secondary=b)
    messages(folder, variant, details('C', geometry))
    expected = {'PROBE': report(3, geometry)}
    if variant != 'reference':
        low = 0 if '/e' in options.lower() else geometry[0]
        # qemu reserves the final kib for the extended bios data area.
        top = (639 - low) * 64
        expected['CEILING'] = struct.pack('<3H', top, top-0x1000, top-0x1101)
    verify(variant, actual, expected)
    if (folder / f'{variant}-b.img').read_bytes() != b.read_bytes():
        raise RuntimeError(f'{variant} changed B during RAMDrive file or sector I/O')


BAD = 'RAMDrive: Invalid parameter'
ERRORS = (
    (('8', '/u', '64 /e /a', '1024', '/a'),
     (BAD, BAD, BAD, 'RAMDrive: Insufficient memory', 'RAMDrive: Expanded Memory Manager not present')),
    (('32 384', '64 512 1', '64 256 32 1', '4097 /E'), (BAD,) * 4),
)


def diagnostics(folder, variant, requests, errors):
    config = '\n'.join('device=ramdrive.sys ' + options for options in (*requests, '/E 64'))
    expected = [item for err in errors for item in (HEADER + 'C:', err)] + details('C', DEFAULT)
    disk = init(folder, variant, config, 'check c>probe')
    actual = reference.boot(folder, disk, variant)
    messages(folder, variant, expected)
    verify(variant, actual, {'PROBE': report(3, DEFAULT)})


def maximum(folder, variant):
    config = 'device=ramdrive.sys 4096 128 2 /e\ndevice=ramdrive.sys 4096 /e\nlastdrive=b'
    disk = init(folder, variant, config, 'check c>rc\ncheck d>rd')
    actual = reference.boot(folder, disk, variant)
    first, second = (4096, 128, 4, 16, 24, 2046), (4096, 512, 64, 4, 6, 2045)
    messages(folder, variant, details('C', first) + details('D', second))
    verify(variant, actual, {'RC': report(3, first, 4, 4), 'RD': report(4, second, 4, 4)})


# exercise the second driver's 4 mib extent even when there is no b disk.
# reboot the exact same physical image. both volumes must start empty again.
BATCH = r'''path a:\
check c>first
check d>second
if exist c:\gone echo fail>stale
if exist d:\gone echo fail>stale
echo vanish>c:\gone
echo vanish>d:\gone
md c:\src
echo outer>c:\src\hello.txt
echo second>d:\hello.txt
subst e: c:\src
type e:hello.txt>sub
join d: c:\mnt
join>mapping
type c:\mnt\hello.txt>joinout
copy seed.dat c:\src\mirror.dat>copied
copy c:\src\mirror.dat c:\mnt\two.dat>copy2
c:
cd \mnt
cd>a:\current
cd..
cd>a:\after
a:
join d: /d
copy d:\two.dat saved.dat>copy3
ren c:\src\mirror.dat other.dat
copy e:\other.dat renamed.dat>copy4
subst e: /d
assign c=d
type c:\hello.txt>mapped
assign d=c
type d:\src\hello.txt>reverse
assign b=d
type b:\hello.txt>floppy
assign'''


def restart(folder, variant):
    config = 'DEVICE=ramdrive.sys /e 128 128 9\ndevice = A:\\RAMDRIVE.SYS 256 512 64 /e'
    disk = init(folder, variant, config, BATCH)
    put(disk, 'SEED.DAT', PAYLOAD)
    expected = {'FIRST': report(3, TINY, 4), 'SECOND': report(4, SECOND, 4), 'STALE': b'',
                'SUB': b'outer\r\n', 'JOINOUT': b'second\r\n', 'MAPPING': b'D: => C:\\MNT\r\n',
                'CURRENT': b'C:\\MNT\r\n', 'AFTER': b'C:\\\r\n', 'MAPPED': b'second\r\n',
                'REVERSE': b'outer\r\n', 'FLOPPY': b'second\r\n',
                'SAVED.DAT': PAYLOAD, 'RENAMED.DAT': PAYLOAD}
    for iteration in range(2):
        where = folder / str(iteration)
        where.mkdir()
        files = reference.boot(where, disk, variant)
        verify(variant, files, expected)
        if {'GONE', 'SRC', 'MNT', 'TWO.DAT', 'HELLO.TXT'} & files.keys():
            raise RuntimeError(f'{variant} leaked RAMDrive contents to A')
        disk = where / f'{variant}.img'


def refused(folder, variant):
    # on a 512-byte dos boot, a 1024-byte sector request is rejected
    # after the configuration summary. keep booting without a key prompt.
    config = ('rem boundary\nDEVICE=RAMDRIVE.SYS 16 1024 /E\ndevice=RAMDRIVE.SYS\n'
              'device=RAMDRIVE.SYS /E\ndevice=RAMDRIVE.SYS /E')
    disk = init(folder, variant, config, 'check c>rc\ncheck d>rd')
    actual = reference.boot(folder, disk, variant)
    text = (details('C', (16, 1024, 64, 1, 1, 12))
            + ['Sector size too large in file RAMDRIVE.SYS', 'Error in CONFIG.SYS line 2']
            + details('C', DEFAULT) + details('D', DEFAULT)
            + [HEADER + 'E:', 'RAMDrive: Insufficient memory'])
    messages(folder, variant, text)
    verify(variant, actual, {'RC': report(3, DEFAULT, 4), 'RD': report(4, DEFAULT, 4)})


def raw_copy(folder, variant):
    # a blank b must not appear as a mounted drive. replacing it through
    # diskcopy should revalidate b while preserving c and d and their data.
    config = 'lastdrive=b\ndevice=\\DOS\\RAMDRIVE.SYS 128 /e\ndevice=ramdrive.sys 256 /e'
    batch = r'''join b: bad
if errorlevel 1 echo refused>result
echo ramone>c:\one
echo ramtwo>d:\two
diskcopy a: b:<yes
type c:\one>first
type d:\two>second
type b:\result>mounted'''
    disk = init(folder, variant, config, batch)
    put(disk, 'YES', b' n')
    b = folder / 'b.img'
    b.write_bytes(bytes(disk.stat().st_size))
    actual = reference.boot(folder, disk, variant, secondary=b)
    verify(variant, actual, {'RESULT': b'refused\r\n', 'FIRST': b'ramone\r\n',
                             'SECOND': b'ramtwo\r\n', 'MOUNTED': b'refused\r\n'})
    if 'BAD' in actual:
        raise RuntimeError(f'{variant} permitted JOIN on an unmounted B')
    subprocess.run(['fsck.fat', '-n', folder / f'{variant}-b.img'], check=True)


def exercise(variant):
    for options, geometry in CASES:
        with tempfile.TemporaryDirectory() as work:
            geometry_case(Path(work), variant, options, geometry)
    for requests, errors in ERRORS:
        with tempfile.TemporaryDirectory() as work:
            diagnostics(Path(work), variant, requests, errors)
    with tempfile.TemporaryDirectory() as work:
        maximum(Path(work), variant)
    with tempfile.TemporaryDirectory() as work:
        restart(Path(work), variant)
    if variant != 'reference':
        with tempfile.TemporaryDirectory() as work:
            refused(Path(work), variant)
        with tempfile.TemporaryDirectory() as work:
            raw_copy(Path(work), variant)
    print(f'{variant} passed RAMDrive geometry, sector, file, mapping and cold boot checks')


if __name__ == '__main__':
    if not ORIGINAL:
        print('Original RAMDrive comparison skipped. Rebuild the reference system to enable it.')
    for kernel in VARIANTS:
        exercise(kernel)
