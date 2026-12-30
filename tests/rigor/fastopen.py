"""compare fastopen on removable media and a disposable fixed volume."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from images import boot

# sysdispmsg writes all errors to stdout, including spaces consumed by
# sysparse. the installer checks a drive before processing its counts.
REMOVABLE = [
    ('fastopen', 'Required parameter missing'),
    ('FASTOPEN,', 'Required parameter missing'),
    ('fastopen /?', 'Invalid switch -  /?'),
    ('fastopen/X', 'Invalid parameter - /X'),
    ('fastopen /x a:', 'Invalid parameter -  /x '),
    ('fastopen /x:foo', 'Invalid parameter -  /x:foo'),
    ('fastopen /S  b:', 'Invalid switch -  /S  '),
    ('fastopen /x0', 'Invalid switch -  /x0'),
    ('fastopen //', 'Invalid switch -  /'),
    ('fastopen c', 'Invalid parameter -  c'),
    ('fastopen a;', 'Invalid parameter -  a;'),
    ('fastopen c=x', 'Invalid parameter -  c='),
    ('fastopen foo = bar', 'Invalid parameter -  foo ='),
    ('fastopen  3:    a:', 'Invalid parameter -   3:    '),
    ('fastopen a:\\bad', 'Invalid parameter -  a:\\bad'),
    ('fastopen a:', '\r\nCannot use FASTOPEN for drive A:'),
    ('fastopen B:=9', '\r\nCannot use FASTOPEN for drive B:'),
    ('fastopen A:=(35,2) /x', '\r\nCannot use FASTOPEN for drive A:'),
    ('fastopen C:', '\r\nInvalid drive specification C:'),
    ('fastopen z:/x', '\r\nInvalid drive specification Z:'),
]

PAGE = '\r\nFASTOPEN EMS entry count exceeded.  Use fewer entries'
NO_EMS = '\r\nExpanded memory not available'
FIXED = [
    ('=9', '\r\nInvalid file/directory entry'),
    ('=0', '\r\nInvalid file/directory entry'),
    ('=1000', '\r\nInvalid file/directory entry'),
    ('=(9,1)', '\r\nInvalid file/directory entry'),
    ('=(10,0)', '\r\nInvalid extent entry'),
    ('=(999,1000)', '\r\nInvalid extent entry'),
    ('=(,0)', '\r\nInvalid extent entry'),
    ('=(,888) @:=(,888)', '\r\nToo many extent entries'),
    ('=+10', 'Invalid parameter - +10'),
    ('=x', 'Invalid parameter - x'),
    ('=(10,  abc  )', 'Invalid parameter -   abc  '),
    ('=(x,1)', 'Invalid parameter - x,1'),
    ('=()', 'Invalid parameter - '),
    ('=10 @:=(11,abc)', '\r\nSame drive specified more than once'),
    ('=10 @:=(2,x)', '\r\nInvalid file/directory entry'),
    ('=(10,1)+', 'Invalid parameter - +'),
    ('=(10,1),@:=10', '\r\nSame drive specified more than once'),
    ('=(10,1)=b', 'Invalid parameter - b'),
    ('=4294967296', 'Invalid parameter - 4294967296'),
    ('=65545', '\r\nInvalid file/directory entry'),
    ('=65546 /x', NO_EMS),
    ('=11 20', 'Invalid parameter - 20'),
    ('=11 z:', '\r\nInvalid drive specification Z:'),
    ('=11 @:=12', '\r\nSame drive specified more than once'),
    (' @:', '\r\nSame drive specified more than once'),
    (' /?', 'Invalid switch - /?'),
    ('/x:', 'Invalid parameter - /x:'),
    ('/x /x', 'Invalid parameter - /x'),
    ('/x', NO_EMS), ('=308 /x', NO_EMS), ('=309 /x', PAGE),
    ('=(,787)/X', NO_EMS), ('=(,788)/X', PAGE),
    ('=(224,14)/X', NO_EMS), ('=(224,15)/X', PAGE),
    ('=(999,999) /X', PAGE),
]

OFFSETS = (1020, 1020, 3071, 4093, 123, 100, 6111, 8189, 525, 4101, 1020, 1020)


def fixed_disk(folder):
    # the original bios enumerates this partition as c. keep matching
    # chs and lba limits, a single reserved sector and a dos oem field.
    disk = folder / 'fixed.img'
    mbr = bytearray(512)
    mbr[446:462] = struct.pack('<8BII', 0x80, 1, 1, 0, 4, 15, 63, 63, 63, 64449)
    mbr[510:] = b'\x55\xaa'
    with disk.open('wb') as out:
        out.write(mbr)
        out.truncate(63 * 16 * 64 * 512)
    subprocess.run(['mkfs.fat', '-F', '16', '-a', '-R', '1', '-g', '16/63', '-s', '2',
                    '--offset=63', '-h', '63', disk], check=True)
    with disk.open('r+b') as out:
        out.seek(63 * 512 + 3)
        out.write(b'MSDOS4.0')
    return disk


def check_vectors(variant, data, active):
    if len(data) != 30 or data[:2] != b'\1\0':
        raise RuntimeError(f'{variant} fixed media query failed {data!r}')
    for i, installed in enumerate(active):
        ax, bx, cx, dx, si, di, cf = struct.unpack_from('<7H', data, 2 + i * 14)
        # the reference segment depends on tsr size. a free name vector
        # points to dos itself, and a free extent vector is null.
        owner = ax not in (0, cx) if installed else ax == (0 if i else cx)
        if not (owner and cx and (bx, dx, si, di, cf) == (4 * i, i, 65535, 0x1068 + 4 * i, installed)):
            raise RuntimeError(f'{variant} unexpected FastInit vector {i} in {data.hex()}')


def exercise(folder, variant, spec, active, full):
    disk = folder / 'input.img'
    fixed = None
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        fixed = fixed_disk(folder)
        volume = f'{fixed}@@{63 * 512}'
        drive = 'C'
    else:
        # both ports name their sole mounted volume a. use an f8 fat16
        # bpb so ioctl classifies it as a fixed local drive.
        subprocess.run(['mkfs.fat', '--invariant', '-F', '16', '-s', '1', '-C',
                        disk, '2400'], check=True)
        volume, drive = disk, 'A'
    lines = ['@echo off', f'probe {drive}>before']
    expected = {}

    def invoke(suffix, reply, status):
        key = f'O{len(expected)}'
        lines.append(f'fastopen {drive}:' + suffix.replace('@', drive) + '>' + key)
        lines.append(f'if errorlevel {status + 1} echo high{key}>>wrong')
        if status:
            lines.append(f'if not errorlevel 1 echo low{key}>>wrong')
        expected[key] = (reply + '\r\n').encode()

    if full:
        for tail, message in FIXED:
            invoke(tail, message, 1)
        lines.append(f'probe {drive}>failed')
    invoke(spec, '\r\nFASTOPEN installed', 0)
    lines.append(f'probe {drive}>after')
    invoke(' /x', '\r\nFASTOPEN already installed', 1)
    invoke('=0', '\r\nInvalid file/directory entry', 1)
    if full:
        seeds = []
        for i in range(2):
            data = bytes((n * 7 + 31 * i) % 256 for n in range(9216))
            seeds.append(data)
            subprocess.run(['mmd', '-i', volume, f'::D{i}'], check=True)
            subprocess.run(['mcopy', '-i', volume, '-', f'::D{i}/DATA.BIN'], input=data, check=True)
        expected['SEEK'] = b''.join(seeds[i % 2][off:off+49] for i, off in enumerate(OFFSETS))
        lines += [f'readtest {drive}>seek', 'if errorlevel 1 echo read>>wrong',
                  f'echo old>{drive}:tag.txt', f'type {drive}:tag.txt>old',
                  f'ren {drive}:tag.txt new.txt', f'echo fresh>{drive}:tag.txt',
                  f'type {drive}:new.txt>renamed', f'del {drive}:new.txt',
                  f'type {drive}:tag.txt>fresh', f'if exist {drive}:new.txt echo stale>>wrong']
        expected.update(OLD=b'old\r\n', RENAMED=b'old\r\n', FRESH=b'fresh\r\n')
    lines += ['echo commands complete', '']
    sources = {'AUTOEXEC.BAT': '\r\n'.join(lines).encode(), 'PROBE.COM': client(folder, 'fastopen'),
               'READTEST.COM': client(folder, 'fastread')}
    for name, payload in sources.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=payload, check=True)
    actual = reference.boot(folder, disk, variant, fixed)
    if variant != 'reference' and 'FASTOPEN.EXE' in actual:
        raise RuntimeError(f'{variant} included the original program')
    if actual.get('WRONG'):
        raise RuntimeError(f'{variant} failed status or file checks {actual["WRONG"]!r}')
    diff = list(reference.differences(variant, expected, {k: v for k, v in actual.items() if k in expected}))
    if diff:
        raise RuntimeError('\n'.join(diff))
    check_vectors(variant, actual['BEFORE'], (False, False))
    if full:
        check_vectors(variant, actual['FAILED'], (False, False))
    check_vectors(variant, actual['AFTER'], active)
    print(f'{variant} passed FASTOPEN {drive}:{spec} and both FastInit queries')


def cache_matrix(folder, variant, bits, size, sectors):
    disk = folder / 'cache.img'
    subprocess.run(['mkfs.fat', '--invariant', '-F', str(bits), '-s', str(sectors),
                    '-M', '248', '-C', disk, str(size)], check=True)

    def put(name, data):
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)

    put('AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    put('READTEST.COM', client(folder, 'fastread'))
    for i in range(2):
        subprocess.run(['mmd', '-i', disk, f'::D{i}'], check=True)
    for i in range(11):
        put(f'F{i}.TXT', f'file{i}\r\n'.encode())
    # divide the first file into two runs separated by one allocated cluster.
    put('HOLE', bytes(4 * 512 * sectors))
    put('SPLIT', bytes(10))
    subprocess.run(['mdel', '-i', disk, '::HOLE'], check=True)
    seeds = []
    for i in range(2):
        data = bytearray(65 + (n * 7 + 11 * i) % 26 for n in range(9216))
        data[1067:1069] = b'\r\n'
        put(f'D{i}/DATA.BIN', data)
        seeds.append(data)
    expected = b''.join(seeds[i % 2][off:off+49] for i, off in enumerate(OFFSETS))
    cases = [(b'fastopen a:=(10,1)', b'\r\nFASTOPEN installed\r\n'), (b'readtest A', expected)]
    cases += [(f'type f{i}.txt'.encode(), f'file{i}\r\n'.encode()) for i in [*range(10), 0, 10]]
    volume = disk.read_bytes()
    if boot(folder, disk, cases, variant) != volume:
        raise RuntimeError(f'{variant} changed the disk during cached reads')

    # the last ten distinct names include f0, whose hit must keep it from
    # being evicted by f10. locate their live root pointers in the native
    # scratch area or assembly payload without assuming a linker address.
    pointers = [0x1000000 + volume.index(f'F{i:<7}TXT'.encode()) for i in [0, *range(2, 11)]]
    with (folder / 'ram').open('rb') as guest:
        guest.seek(0x9c0000 if variant == 'native' else 0x200000)
        ram = guest.read(0x8000 if variant == 'native' else 0x200000)
    slots = sorted(ram.find(struct.pack('<II', 0, ptr)) for ptr in pointers)
    if slots[0] < 0 or slots != list(range(slots[0], slots[0] + 160, 16)):
        raise RuntimeError(f'{variant} failed FASTOPEN name eviction {slots}')

    # verify both sides of the gap in the first chain and a separate
    # head for the second file. each tuple stores head, start, disk, end.
    p = slots[0] + 0x4000
    runs = [r for r in struct.iter_unpack('<4HII', ram[p:p + 12 * 16]) if r[4]]
    first = struct.unpack_from('<H', volume, volume.index(b'DATA    BIN') + 26)[0]
    if not (any(h == first and a < 4 and d == h + a and b == 4 for h, a, d, b, _, _ in runs)
            and any(h == first and a >= 4 and d == h + a + 1 and a < b for h, a, d, b, _, _ in runs)
            and any(h != first and a < b and d == h + a for h, a, d, b, _, _ in runs)):
        raise RuntimeError(f'{variant} failed FASTOPEN extent checks {runs}')
    print(f'{variant} FAT{bits} with {sectors} sectors per cluster passed FASTOPEN eviction and seeks')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        cases = [(line, 1, (message + '\r\n').encode(), b'') for line, message in REMOVABLE]
        reference.utility_cases(Path(work), 'FASTOPEN', cases)
        print(f'{len(cases)} FASTOPEN floppy commands passed')
    variants = reference.PORTS
    if reference.REFERENCE.is_file():
        variants = ('reference', *variants)
    else:
        print('original FASTOPEN comparison skipped because the reference floppy is absent')
    for spec, active in [('', (True, True)), ('=10', (True, False)), ('=(,9)', (False, True)),
                         ('=(10,1)', (True, True))]:
        for variant in variants:
            with tempfile.TemporaryDirectory() as work:
                exercise(Path(work), variant, spec, active, spec == '=(10,1)')

    for bits, size, sectors in [(12, 1440, 1), (12, 1440, 2), (16, 2400, 1)]:
        for variant in reference.PORTS:
            with tempfile.TemporaryDirectory() as work:
                cache_matrix(Path(work), variant, bits, size, sectors)
