"""command dir and vol on identical disks, including space used by dir itself."""

import argparse
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import time

from chkdsk import Volume, put, word
from country import TABLE
import reference
from system import screen

GROUPS = (
    ('dir box', 'dir box /w', 'dir box /p', 'dir /w/p box', r'dir box\*',
     r'dir box\*.', r'dir box\z*', r'dir box\none', r'dir missing\*.*', 'dir box\\',
     r'dir box\?', r'dir box\sub', r'dir /w box\s*', 'dir/w box', 'dir box /w/p'),
    ('dir /?', 'dir /b', 'dir /w/w', 'dir /p/p', 'dir box box', 'dir /w box /w',
     'dir box /a', 'dir /wp', 'dir //w', 'dir /', 'dir "/W"', 'dir z:', 'dir con',
     'dir nul', 'dir box,', r'dir z:\file'),
    (r'dir .\box', r'dir\box', 'dir.box', 'dir;box', 'dir=box', 'dir,box',
     'dir+box', 'dir"box"', 'dir box/w', 'dir /wbox', 'dir box //', r'dir..\box',
     r'dir\box\.', r'dir box\s?b', r'dir box\*.txt /w', 'dir box/*.txt'),
    ('cd box', 'dir', 'dir.', 'dir /w', r'dir\box', 'dir ...', r'dir..\box',
     r'dir\box\..\box', r'dir\box\sub\..', 'dir s*', 'dir ?.*', 'dir *.', 'dir z',
     'dir A:*.t*', 'dir z*.txt/w', 'dir *.* /w'),
    ('dir *.sys', 'dir *.com', 'dir /w *.exe', 'dir z:\\', 'dir ..', 'dir missing\\',
     r'dir box\x\z', r'dir box\*.zyx', 'dir box\\z.txt\\', r'dir \box\*.txt',
     'dir /////', 'dir /w=box', r'dir \box\..\box\z.txt', r'dir box\z.txt\*.*'),
    ('dir*.sys', 'dir*', 'dir?', 'dir [', 'dir /x:1', 'dir/w/p/w box',
     'dir /w /p box', 'dir +box', 'dir ;box', 'dir ,box', 'dir  /p  /w /x',
     'dir .txt', r'dir box\*..', r'dir box\z.', r'dir box\z.*'),
    (r'dir box\zzz', r'dir box\sub.', r'dir box\*.b', r'dir box\*.*', r'dir box\hide',
     r'dir box\sys', r'dir box\s?p', r'dir box\z.txt\zzz', 'dir box\\sub\\',
     'dir /.', 'dir box /w:1', r'dir \box\*.abc /W', 'dir box /p:', 'dir box /w-'),
    # a trailing backslash works when the resolved directory is a drive root.
    ('dir /w .', 'dir /w \\', 'dir /w a:\\', 'dir /w A:', 'dir /w \\*.out',
     'dir /w *.', 'dir /w box\\..\\', 'dir /w box\\..', 'dir /w box\\.', 'dir /w \\box\\',
     'dir /w .\\', 'cd box', 'dir /w .\\', 'dir /w ..\\', 'dir /w ..'),
    ('dir z: /x', 'dir z: boo', 'dir box+w', 'dir /w,box', 'dir /w;box',
     'dir box;', 'dir /w /p /p', 'dir box /b:1', r'dir box\z.txt /P /w',
     'dir box /w /v', 'dir box /-w', 'dir box /W:', 'dir box /w:/p', 'dir box /P-'),
)
VOLUME = (
    ('vol', 'vol a:', 'vol A:', 'vol    a:  ', 'vol z:',
     'vol c:', 'vol 1:', 'vol a', 'vol a:\\', 'vol foo',
     'vol /?', 'vol a: z:', 'vol z: /w', 'vol a: /w', 'vol /w a:'),
    ('vol /x', 'vol/w', 'vol.', 'vol\\', 'vol a:abc',
     'vol a:;', 'vol a:,', 'vol a:;a:', 'vol=a:', 'vol ,a:',
     'vol+', 'vol a: /p', 'vol /p a:', 'vol a: a:', 'vol a: foo'),
    ('vol ,', 'vol :', 'vol a::', 'vol a:/b', 'vol a:\\foo',
     'vol "a:"', 'vol [', 'vol z: foo', 'vol foo a:', 'vol 123',
     'vol ?:', 'volz:', 'vol a: /?', 'vol a: /xyz'),
)
PRESS = b'Press any key to continue . . .'


def fixture(disk, bits, commands, page=False):
    """use fixed packed fat dates, including midnight, noon and a zero date."""
    put(disk, 'CODE.COM', bytes.fromhex('b8 07 4c cd 21'))
    lines = ['@echo off', 'code.com', 'echo begin']
    for i, command in enumerate(commands):
        lines.extend([f'{command}>\\F{i}.OUT', f'if errorlevel 8 echo high {i}',
                      f'if not errorlevel 7 echo low {i}'])
    put(disk, 'AUTOEXEC.BAT', '\r\n'.join([*lines, 'echo commands complete', '']).encode())
    subprocess.run(['mmd', '-i', disk, '::BOX', '::BOX/SUB'], check=True)
    for name, size in (('Z.TXT', 3), ('ZZZ', 2), ('W', 0), ('ABCDEF12.ABC', 42),
                       ('HIDE', 3), ('SYS', 10), ('X.TXT', 1000), ('T.B', 1)):
        put(disk, 'BOX/' + name, b'x' * size)
    if page:
        for i in range(110):
            put(disk, f'BOX/F{i:03}.TXT', b'x')
    vol = Volume(disk, bits)
    start = vol.data + (word(vol.buf, vol.entry(b'BOX        ') + 26) - 2) * vol.unit
    for i, (hour, minute) in enumerate([(0, 0), (1, 1), (12, 0), (23, 59), (0, 0),
                                         (11, 5), (9, 45), (8, 0), (18, 30), (10, 10), (0, 15)]):
        p = start + 32 * i
        vol.buf[p + 11] |= {3: 1, 7: 2, 8: 4}.get(i, 0)
        date = 0 if i == 5 else ((19 + i) << 9) | ((i + 1) << 5) | (i + 17)
        struct.pack_into('<HH', vol.buf, p + 22, hour * 2048 + minute * 32, date)
    disk.write_bytes(vol.buf)


def compare(folder, disk, variant, commands, page=False, secondary=None):
    sent = 0

    def advance(channel, rows):
        nonlocal sent
        # the prompt goes to the redirected file, including both newlines.
        if b'begin' in rows and time.monotonic() - sent >= 0.18:
            reference.monitor(channel, 'send-key', keys=[dict(type='qcode', data='spc')],
                              **{'hold-time': 20})
            sent = time.monotonic()

    tree = reference.boot(folder, disk, variant, feed=advance if page else None, secondary=secondary)
    rows = screen(folder)
    errors = rows[rows.index(b'begin') + 1:-2]
    assert not any(line.startswith((b'high ', b'low ')) for line in errors), (variant, errors)
    return errors, [tree.get(f'F{i}.OUT') for i in range(len(commands))]


def check(variant, commands, expected, actual):
    problems = []
    if expected[0] != actual[0]:
        problems.append(f'expected console {expected[0]!r}, got {actual[0]!r}')
    for cmd, want, got in zip(commands, expected[1], actual[1]):
        if want == got:
            continue
        offset = next((i for i, (x, y) in enumerate(zip(want or b'', got or b'')) if x != y),
                      min(len(want or b''), len(got or b'')))
        span = slice(max(0, offset - 8), offset + 48)
        problems.append(f'{cmd!r} at {offset}, expected {None if want is None else want[span]!r}, '
                        f'got {None if got is None else got[span]!r}')
    assert not problems, (variant, problems)


def exercise(commands, layout=None, page=False, country=None, label=False):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        if layout:
            bits, sectors, kib = layout
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            '-n', 'LIST', disk, str(kib)], check=True)
        else:
            bits = 12
            shutil.copyfile(reference.REFERENCE, disk)
        if country:
            put(disk, 'COUNTRY.SYS', TABLE.read_bytes())
            put(disk, 'CONFIG.SYS', f'country={country}\r\n'.encode())
        fixture(disk, bits, commands, page)
        if label:
            subprocess.run(['mlabel', '-i', disk, '::EXAMPLE'], check=True)
        variants = reference.PORTS if layout else ('reference', *reference.PORTS)
        expected = compare(folder, disk, variants[0], commands, page)
        if page:
            assert [data.count(PRESS) for data in expected[1]] == [5, 1]
        if layout:
            listing, wide = expected[1]
            assert b' Directory of  A:\\BOX\r\n\r\n' in listing and b'        9 File(s)' in listing
            assert b'Z        TXT\tZZZ         \r\n' in wide
        for variant in variants[1:]:
            check(variant, commands, expected, compare(folder, disk, variant, commands, page))
        print(variants, 'matched', len(commands), 'VOL cases on' if label else 'DIR cases on',
              country or layout or 'the original disk')


def two_drives():
    commands = ('vol b:', 'dir b:box', r'dir b:\box\z', 'dir b:box /w', 'dir b: /w',
                'cd b:box', 'dir b:', 'dir b:*.txt /w', 'vol a:', 'dir box')
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        first, second = folder / 'start.img', folder / 'other.img'
        shutil.copyfile(reference.REFERENCE, first)
        fixture(first, 12, commands)
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', '12', '-n', 'OTHER', second, '1440'],
                       check=True)
        fixture(second, 12, ())
        original = second.read_bytes()
        expected = compare(folder, first, 'reference', commands, secondary=second)
        assert b' Volume in drive B is OTHER' in expected[1][0]
        assert b' Directory of  B:\\BOX\r\n' in expected[1][6]
        for variant in reference.PORTS:
            check(variant, commands, expected, compare(folder, first, variant, commands, secondary=second))
            assert (folder / f'{variant}-b.img').read_bytes() == original
        print('both ports matched DIR and VOL on B with all output redirected to A')


def country_pairs():
    data = TABLE.read_bytes()
    start, = struct.unpack_from('<I', data, 19)
    for i in range(word(data, start)):
        country, page = struct.unpack_from('<HH', data, start + 4 + 14 * i)
        yield f'{country:03},{page}'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--all-pages', action='store_true')
    args = parser.parse_args()
    if reference.REFERENCE.is_file():
        for group in VOLUME:
            exercise(group, label=True)
        for group in GROUPS:
            exercise(group)
        two_drives()
        exercise(('dir box/p', 'dir box/w/p'), page=True)
        for country in country_pairs() if args.all_pages else ('033', '044', '046', '049', '081', '972'):
            exercise(('dir box',), country=country)
    else:
        print('original DIR comparisons skipped because the archive is absent')
    for layout in ((12, 1, 1440), (12, 2, 1440), (16, 1, 4096)):
        exercise(('dir box', 'dir box /w'), layout)
