"""exercise the us xcopy command on independent, disposable volumes."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

import reference

STAMP = int(time.mktime((1998, 4, 1, 3, 5, 6, 0, 0, -1)))
ONE = b'\x00\x1a\xff' + bytes(range(256)) * 9
ORIGINAL = {
    'SRC/ONE.TXT': ONE, 'SRC/TWO.DAT': b'no archive bit', 'SRC/THREE.TXT': b'read only',
    'SRC/SUB/FIRST.TXT': b'nested', 'SRC/SUB/NEST/LAST.DAT': b'leaf', 'SRC/HIDE': b'hidden',
    'SRC/SYSTEM': b'system', 'ZERO': b'', 'RO': b'keep', 'CHOOSE': b'f', 'DIR': b'D',
    'ASK': b'ynY', 'DST/ONE.TXT': b'longer' * 600,
}
DIRS = ('SRC', 'SRC/SUB', 'SRC/SUB/NEST', 'SRC/EMPTY', 'DST', 'MORE')
PATHS = [name.replace('/', '\\') for name in list(ORIGINAL)[:5]]
READ = 'Reading source file(s)...\r\n'
QUESTION = 'Does {} specify a file name\r\nor directory name on the target\r\n(F = file, D = directory)?{}\r\n'


def copied(names=(), count=None, before=''):
    detail = READ + ''.join(name + '\r\n' for name in names) if names else ''
    number = len(names) if count is None else count
    return (before + detail + f'{number:9} File(s) copied\r\n').encode()


EMPTY = copied()
FIRST = copied(PATHS[:1])
CASES = [
    (r'src\one.txt dst', FIRST, 0, ''),
    (r'src\one.txt', FIRST, 0, ''),
    (r'src\*.txt dst\*.out', copied(PATHS[:3:2]), 0, ''),
    ('src dst /s/v', copied(PATHS), 0, ''),
    (r'src\*.txt more /s', copied(PATHS[0:3:2] + PATHS[3:4]), 0, ''),
    ('src archive\\ /s/e', copied(PATHS), 0, ''),
    ('src\\one.txt new\\dir\\', FIRST, 0, ''),
    (r'src\one.txt dst\ren.bin<choose', copied(PATHS[:1], before=QUESTION.format('REN.BIN', 'f')), 0, ''),
    (r'src\one.txt fresh<dir', copied(PATHS[:1], before=QUESTION.format('FRESH', 'D')), 0, ''),
    ('zero dst', copied(['ZERO']), 0, ''),
    ('src dst /p<ask', copied(count=2, before=''.join(
        f'{name} (Y/N)?{answer}\r\n' for name, answer in zip(PATHS[:3], 'ynY'))), 0, ''),
    ('src dst /w<ask', copied(PATHS[:3], before='Press any key to begin copying file(s)y\r\n'), 0, ''),
    ('src dst /e', copied(PATHS[:3]), 0, ''),
    (r'src\one.txt dst /d:04-01-98', FIRST, 0, ''),
    (r'src\one.txt dst /d:04-02-1998', EMPTY, 0, ''),
    ('src dst /d:1-1-80', copied(PATHS[:3]), 0, ''),
    ('src dst /d:01-01-2099', EMPTY, 0, ''),
    ('src dst /m/a', copied(PATHS[:3:2]), 0, ''),
    ('src dst /a/m/v', copied(PATHS[:3:2]), 0, ''),
    ('src dst /a', EMPTY, 0, ''),
    ('absent dst', copied(before='File not found - ABSENT\r\n'), 0, ''),
    (r'src\zz* dst', copied(before='File not found - ZZ??????\r\n'), 0, ''),
    (r'src\empty dst', copied(before='File not found - ????????.???\r\n'), 0, ''),
    (r'src\one.txt src', copied(PATHS[:1], 0), 0, 'File cannot be copied onto itself'),
    (r'src\one.txt ro<choose', copied(PATHS[:1], 0, QUESTION.format('RO', 'f')), 4, 'Access denied'),
    (r'src\one.txt nul<choose', copied(before=QUESTION.format('NUL', 'f') + READ +
        PATHS[0] + '\r\nCannot XCOPY to a reserved device\r\n'), 0, ''),
    ('nul dst', EMPTY, 4, 'Cannot XCOPY from a reserved device'),
    (r'missing\one dst', EMPTY, 4, 'Invalid path'),
    (r'src src\new\child /s<dir', copied(before=QUESTION.format('CHILD', 'D')), 4,
     'Cannot perform a cyclic copy'),
    (r'src src\empty /s', EMPTY, 4, 'Cannot perform a cyclic copy'),
    ('z:src dst', EMPTY, 4, 'Invalid drive specification'),
    ('src dst /s/s', EMPTY, 4, 'Invalid switch - /s'),
    ('src dst /q', EMPTY, 4, 'Invalid switch - /q'),
    ('src dst /d:2-29-2001', EMPTY, 4, 'Invalid date'),
    ('src dst /d:invalid', EMPTY, 4, 'Invalid parameter - /d:invalid'),
    ('src dst extra', EMPTY, 4, 'Invalid number of parameters - extra'),
    ('', EMPTY, 4, 'Invalid number of parameters'),
    ('/?', EMPTY, 4, 'Invalid switch -  /?'),
]


def prepare(disk):
    subprocess.run(['mmd', '-i', disk, '::TEST', *['::TEST/' + name for name in DIRS]], check=True)
    for name, data in ORIGINAL.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::TEST/' + name], input=data, check=True)
    # give the first file a timestamp independent of the emulated clock.
    source = disk.parent / 'dated.bin'
    source.write_bytes(ONE)
    os.utime(source, (STAMP, STAMP))
    subprocess.run(['mcopy', '-o', '-m', '-i', disk, source, '::TEST/SRC/ONE.TXT'], check=True)
    for name, option in (('RO', '+r'), ('SRC/TWO.DAT', '-a'), ('SRC/HIDE', '+h'),
                         ('SRC/SYSTEM', '+s'), ('SRC/THREE.TXT', '+r')):
        subprocess.run(['mattrib', '-i', disk, option, '::TEST/' + name], check=True)
    lines = ['@echo off', 'path a:\\', 'cd test', 'echo XCOPY cases']
    levels = bytearray()
    outputs = {}
    for i, (args, expected, code, _) in enumerate(CASES):
        output = f'R{i}.OUT'
        lines.append(f'xcopy {args}>\\{output}')
        outputs[output] = expected
        for level in (code + 1, code):
            if level:
                lines.append(f'if errorlevel {level} echo {i}-{level}>>\\LEVELS')
                if code == level:
                    levels.extend(f'{i}-{level}\r\n'.encode())
    lines.extend(['cd>\\CWD.OUT', 'echo commands complete'])
    outputs['LEVELS'] = bytes(levels)
    outputs['CWD.OUT'] = b'A:\\TEST\r\n'
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'],
                   input=('\r\n'.join(lines) + '\r\n').encode(), check=True)
    tree = {**dict.fromkeys(DIRS), **ORIGINAL, 'ONE.TXT': ONE, 'DST/ONE.OUT': ONE,
            'DST/THREE.OUT': ORIGINAL['SRC/THREE.TXT'], 'DST/ZERO': b'', 'DST/REN.BIN': ONE,
            'FRESH': None, 'FRESH/ONE.TXT': ONE, 'NEW': None, 'NEW/DIR': None, 'NEW/DIR/ONE.TXT': ONE}
    for path in ('DST', 'MORE', 'ARCHIVE'):
        tree[path] = tree[path + '/SUB'] = None
        if path != 'MORE':
            tree[path + '/SUB/NEST'] = None
        if path == 'ARCHIVE':
            tree[path + '/EMPTY'] = None
        for name in list(ORIGINAL)[:5]:
            if path != 'MORE' or name.endswith('.TXT'):
                tree[path + name[3:]] = ORIGINAL[name]
    return {**outputs, **{'TEST/' + name: data for name, data in tree.items()}}


def exercise(folder):
    compare = reference.REFERENCE.is_file()
    variants = [('reference', None)] if compare else []
    for layout in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        variants.extend((port, layout) for port in reference.PORTS)
    for number, (port, layout) in enumerate(variants):
        work = folder / f'{port}-{number}'
        work.mkdir()
        disk = work / 'input.img'
        if layout is None:
            shutil.copyfile(reference.REFERENCE, disk)
        else:
            bits, size, sectors = layout
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            disk, str(size)], check=True, stdout=subprocess.DEVNULL)
        expected = prepare(disk)
        actual = reference.boot(work, disk, port)
        found = {name: data for name, data in actual.items()
                 if name in expected or name.startswith('TEST/')}
        failures = list(reference.differences(port, expected, found))
        cells = (work / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, len(cells), 80)]
        messages = [b'XCOPY cases'] + [error.encode() for _, _, _, error in CASES if error]
        if [row for row in rows if row][-len(messages)-2:-2] != messages:
            failures.append(f'{port} unexpected XCOPY messages {rows!r}')
        image = work / f'{port}.img'
        for name, flags in (('SRC/ONE.TXT', b''), ('SRC/THREE.TXT', b'R'),
                            ('DST/THREE.TXT', b'A'), ('DST/ONE.TXT', b'A')):
            attributes = subprocess.check_output(['mattrib', '-i', image, '::TEST/' + name])
            if b''.join(attributes.split()[:-1]) != flags:
                failures.append(f'{port} unexpected XCOPY attributes {attributes!r}')
        copied_file = work / 'dated-copy.bin'
        subprocess.run(['mcopy', '-m', '-i', image, '::TEST/DST/ONE.TXT', copied_file], check=True)
        if int(copied_file.stat().st_mtime) != STAMP:
            failures.append(f'{port} XCOPY did not preserve the source write date and time')
        data = image.read_bytes()
        start = int.from_bytes(data[14:16], 'little') * 512
        size = int.from_bytes(data[22:24], 'little') * 512
        if data[start:start+size] != data[start+size:start+2*size]:
            failures.append(f'{port} XCOPY left mismatched FATs')
        if failures:
            raise RuntimeError('\n'.join(failures))
    source = 'MS-DOS 4.00' if compare else 'recorded results (original comparison skipped)'
    print(f'both ports match {source} on {len(CASES)} XCOPY cases across three FAT layouts')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
