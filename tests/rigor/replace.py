"""run the same replace batch on us dos 4.00 and both bare-metal ports."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

import reference

STAMP = int(time.mktime((2001, 4, 9, 8, 2, 4, 0, 0, -1)))
ONE = b'\x1a\x00' + bytes(range(256)) * 9
TWO = bytes(range(256)) * 259
DIRS = ('SRC', 'DST', 'DST/SUB', 'DST/SUB/DEEP', 'NEW', 'DATES', 'ASK')
INITIAL = {
    'SRC/ONE.TXT': ONE, 'SRC/TWO.DAT': TWO, 'SRC/RO': b'protected',
    'SRC/ZERO': b'', 'SRC/HIDE': b'hidden', 'SRC/SYSTEM': b'system',
    'DST/SUB/DEEP/ONE.TXT': b'old deep', 'DST/SUB/TWO.DAT': b'old sub',
    'DST/ONE.TXT': b'old' * 1700, 'DST/RO': b'old ro', 'DST/ZERO': b'truncate',
    'DST/OTHER': b'keep', 'DST/HIDE': b'keep hidden', 'DST/SYSTEM': b'keep system',
    'DATES/ONE.TXT': b'older', 'DATES/RO': b'newer', 'DATES/ZERO': b'equal',
    'ASK/ONE.TXT': b'keep', 'NO': b'n', 'YES': b'xY', 'WAIT': b'wy',
}


def report(*files, add=False, denied=False):
    action, suffix = ('Adding', 'added') if add else ('Replacing', 'replaced')
    details = ''.join(f'\r\n{action} A:\\TEST\\{name}\r\n' for name in files)
    if denied:
        details += f'Access denied  - A:\\TEST\\{files[-1]}\r\n'
    count = len(files) - int(denied)
    total = f'{count} file(s)' if count else 'No files'
    return f'{details}\r\n{total} {suffix}\r\n'.encode()


NONE = report()
EMPTY = report(add=True)
FIRST = report(r'DST\ONE.TXT')
CASES = [
    (r'src\*.txt dst', FIRST, 0, ''),
    (r'src\*.txt dst /u', NONE, 0, ''),
    (r'src\*.* dates /u', report(r'DATES\ONE.TXT'), 0, ''),
    (r'src\*.* dates /u', NONE, 0, ''),
    (r'src\*.* dst', report(r'DST\ONE.TXT', r'DST\RO', denied=True), 5, ''),
    (r'src\ro dst', report(r'DST\RO', denied=True), 5, ''),
    (r'src\*.* dst /r/s', report(r'DST\SUB\DEEP\ONE.TXT', r'DST\SUB\TWO.DAT',
                                  r'DST\ONE.TXT', r'DST\RO', r'DST\ZERO'), 0, ''),
    (r'src\*.* dst /r/s/u', NONE, 0, ''),
    (r'src\*.* dst /a', report(r'DST\TWO.DAT', add=True), 0, ''),
    (r'src\*.* dst /a', EMPTY, 0, ''),
    (r'src\*.* new /a', report(r'NEW\ONE.TXT', r'NEW\TWO.DAT', r'NEW\RO', r'NEW\ZERO', add=True), 0, ''),
    (r'src\one.txt . /a', report('ONE.TXT', add=True), 0, ''),
    (r'src\one.txt', report('ONE.TXT'), 0, ''),
    (r'src\one.txt a:', report('ONE.TXT'), 0, ''),
    (r'/r a:src\?ne.txt;dst', FIRST, 0, ''),
    (r'a:\test\src\one.txt,\test\dst', FIRST, 0, ''),
    (r'src\one.txt src', NONE, 0, r'File cannot be copied onto itself - A:\TEST\SRC\ONE.TXT'),
    (r'src\*.zzz dst', b'\r\nNo files found - A:\\TEST\\SRC\\*.ZZZ\r\n', 2, ''),
    ('src dst /a', b'\r\nNo files found - A:\\TEST\\SRC\r\n', 2, ''),
    (r'bad\one dst', b'Path not found - A:\\TEST\\BAD\\ONE\r\n' + NONE, 3, ''),
    (r'src\one.txt absent', b'Path not found - A:\\TEST\\ABSENT\r\n' + NONE, 3, ''),
    (r'src\one.txt absent /a', EMPTY, 0, ''),
    (r'z:src\a dst', b'Path not found - Z:\\SRC\\A\r\n' + NONE, 3, ''),
    (r'src\one.txt z:', NONE, 15, 'Invalid drive specification - Z:\\'),
    ('', b'', 11, 'Source path required'),
    ('/a', b'', 11, 'Source path required'),
    ('/?', b'', 11, 'Invalid switch - /?'),
    ('src dst /a /u', b'', 11, 'Invalid parameter combination'),
    ('src dst /s/a', b'', 11, 'Invalid parameter combination'),
    ('src dst /s/S', b'', 11, 'Invalid switch - /S'),
    (r'"src\one.txt" dst', FIRST, 0, ''),
    ('src dst /r:', b'', 11, 'Invalid parameter - /r:'),
    ('src dst /su', b'', 11, 'Invalid switch - /su'),
    ('src dst third', b'', 11, 'Too many parameters - third'),
    (r'src\one.txt ask /p<no', NONE, 0, r'Replace A:\TEST\ASK\ONE.TXT? (Y/N)'),
    (r'src\ro ask /a/p<yes', report(r'ASK\RO', add=True), 0, r'Add A:\TEST\ASK\RO? (Y/N)'),
    (r'src\one.txt dst /w/p<wait', FIRST, 0, r'Replace A:\TEST\DST\ONE.TXT? (Y/N)'),
]


def prepare(disk):
    subprocess.run(['mmd', '-i', disk, '::TEST', *['::TEST/' + name for name in DIRS]], check=True)
    file = disk.parent / 'dated.bin'
    for name, data in INITIAL.items():
        stamp = STAMP + {'DATES/ONE.TXT': -2, 'DATES/RO': 2}.get(name, 0)
        file.write_bytes(data)
        os.utime(file, (stamp, stamp))
        subprocess.run(['mcopy', '-m', '-i', disk, file, '::TEST/' + name], check=True)
    for name, flags in (('SRC/HIDE', '+h'), ('SRC/SYSTEM', '+s'), ('SRC/RO', '+r'),
                        ('DST/RO', '+r'), ('DST/RO', '-a'), ('SRC/ONE.TXT', '-a')):
        subprocess.run(['mattrib', '-i', disk, flags, '::TEST/' + name], check=True)

    lines = ['@echo off', 'path a:\\', 'cd test', 'echo REPLACE cases']
    outputs, levels = {}, bytearray()
    for i, (args, expected, code, _) in enumerate(CASES):
        name = f'R{i}.OUT'
        lines.append(f'replace {args}>\\{name}')
        outputs[name] = expected
        for level in (code + 1, code):
            if level:
                lines.append(f'if errorlevel {level} echo {i}-{level}>>\\LEVELS')
                if level == code:
                    levels.extend(f'{i}-{level}\r\n'.encode())
        if '/p' in args:
            lines.append('echo.')
    lines.extend(['cd>\\CWD.OUT', 'echo commands complete'])
    outputs['LEVELS'] = bytes(levels)
    outputs['CWD.OUT'] = b'A:\\TEST\r\n'
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'],
                   input=('\r\n'.join(lines) + '\r\n').encode(), check=True)
    tree = {**dict.fromkeys(DIRS), **INITIAL, 'ONE.TXT': ONE, 'DST/SUB/DEEP/ONE.TXT': ONE,
            'DST/SUB/TWO.DAT': TWO, 'DATES/ONE.TXT': ONE, 'ASK/RO': INITIAL['SRC/RO']}
    for directory in ('DST', 'NEW'):
        for name in ('ONE.TXT', 'TWO.DAT', 'RO', 'ZERO'):
            tree[f'{directory}/{name}'] = INITIAL[f'SRC/{name}']
    return {**outputs, **{'TEST/' + path: data for path, data in tree.items()}}


def check(work, port, disk):
    expected = prepare(disk)
    actual = reference.boot(work, disk, port)
    found = {name: data for name, data in actual.items() if name in expected or name.startswith('TEST/')}
    failures = list(reference.differences(port, expected, found))
    cells = (work / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip() for i in range(0, len(cells), 80)]
    diagnostics = [b'REPLACE cases']
    for args, _, _, message in CASES:
        if '/w' in args:
            diagnostics.append(b'Press any key to continue . . .')
        if message:
            diagnostics.extend([message.encode()] * (2 if '<yes' in args else 1))
    if [row for row in rows if row][-len(diagnostics)-2:-2] != diagnostics:
        failures.append(f'{port} unexpected REPLACE diagnostics {rows!r}')
    image = work / f'{port}.img'
    for name, flags in (('SRC/ONE.TXT', b''), ('SRC/RO', b'AR'), ('DST/RO', b'AR'),
                        ('NEW/RO', b'A'), ('DST/ONE.TXT', b'A')):
        attributes = subprocess.check_output(['mattrib', '-i', image, '::TEST/' + name])
        if b''.join(attributes.split()[:-1]) != flags:
            failures.append(f'{port} unexpected REPLACE attributes {attributes!r}')
    for name in ('DST/ONE.TXT', 'DST/SUB/TWO.DAT', 'DATES/ONE.TXT', 'NEW/RO'):
        file = work / 'copied.bin'
        subprocess.run(['mcopy', '-m', '-o', '-i', image, '::TEST/' + name, file], check=True)
        if int(file.stat().st_mtime) != STAMP:
            failures.append(f'{port} REPLACE did not preserve the source write date and time for {name}')
    data = image.read_bytes()
    start = int.from_bytes(data[14:16], 'little') * 512
    size = int.from_bytes(data[22:24], 'little') * 512
    if data[start:start+size] != data[start+size:start+2*size]:
        failures.append(f'{port} REPLACE left mismatched FATs')
    if failures:
        raise RuntimeError('\n'.join(failures))


def pressure(folder, port, overwrite):
    # a shortage skips the large file and leaves room for the small one.
    mode = 'r' if overwrite else 'a'
    work = folder / f'{port}-space-{mode}'
    work.mkdir()
    disk = work / 'input.img'
    if port == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        subprocess.run(['mcopy', '-o', '-i', disk, reference.REFERENCE.with_name('REPLACE.EXE'), '::/'], check=True)
    else:
        subprocess.run(['mkfs.fat', '--invariant', '-C', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['mmd', '-i', disk, '::SRC', '::DST'], check=True)
    commands = ['@echo off', f'replace src\\*.* dst /{mode}>final.out',
                'if errorlevel 9 echo high', 'if errorlevel 8 echo level8', 'echo commands complete']
    batch = ('\r\n'.join(commands) + '\r\n').encode()
    files = [('SRC/BIG', bytes(16673)), ('SRC/LATER', b'works'), ('AUTOEXEC.BAT', batch)]
    if overwrite:
        files.extend([('DST/BIG', b'keep'), ('DST/LATER', b'change')])
    for name, data in files:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], check=True, input=data)
    if overwrite:
        subprocess.run(['mattrib', '-i', disk, '+r', '::DST/BIG'], check=True)
    listing = subprocess.check_output(['mdir', '-i', disk, '::/'], env=dict(os.environ, LC_ALL='C'))
    free = int(b''.join(listing.strip().splitlines()[-1].split()[:-2]))
    subprocess.run(['mcopy', '-i', disk, '-', '::FILLER'], check=True, input=bytes(free - 5 * 512))
    data = reference.boot(work, disk, port)
    cells = (work / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip() for i in range(0, len(cells), 80)]
    expected = b'\r\nAdding A:\\DST\\BIG\r\n\r\nAdding A:\\DST\\LATER\r\n\r\n1 file(s) added\r\n'
    if overwrite:
        expected = expected.replace(b'Adding', b'Replacing').replace(b'added', b'replaced')
    # dos removes the short destination, even when /r allowed an
    # overwrite of a read-only file. the next file must still be copied.
    if (data.get('FINAL.OUT') != expected or 'DST/BIG' in data
            or data.get('DST/LATER') != b'works'
            or [r for r in rows if r][-4:-2] != [b'Insufficient disk space - A:\\DST\\BIG', b'level8']):
        raise RuntimeError(f'{port} REPLACE did not continue after a full disk {rows!r}')


def exercise(folder):
    program = reference.REFERENCE.with_name('REPLACE.EXE')
    compare = reference.REFERENCE.is_file() and program.is_file()
    if compare:
        work = folder / 'original'
        work.mkdir()
        disk = work / 'input.img'
        shutil.copyfile(reference.REFERENCE, disk)
        subprocess.run(['mcopy', '-o', '-i', disk, program, '::/'], check=True)
        check(work, 'reference', disk)
    for bits, size, sectors in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        for port in reference.PORTS:
            work = folder / f'{port}-{size}'
            work.mkdir()
            disk = work / 'input.img'
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            disk, str(size)], check=True, stdout=subprocess.DEVNULL)
            check(work, port, disk)
    for port in (('reference', *reference.PORTS) if compare else reference.PORTS):
        pressure(folder, port, False)
        pressure(folder, port, True)
    source = 'MS-DOS 4.00' if compare else 'recorded results (original comparison skipped)'
    print(f'both ports match {source} on {len(CASES)} REPLACE cases across three FAT layouts')
    print('full-disk additions and replacements passed with removal of short targets on both ports')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
