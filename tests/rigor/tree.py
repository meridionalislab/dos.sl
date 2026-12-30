"""check tree listings and status codes on both ports against dos 4.00"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT

BRANCHES = b'+---WORK\r\n|   +---ONE\r\n|   |   \\---NEST\r\n|   \\---TWO\r\n\\---DATA\r\n'
GRAPHICS = bytes.maketrans(b'+-\\|', bytes([195, 196, 192, 179]))
EMPTY = b'No sub-directories exist\r\n\n'
FILES = (b'|   START.TXT\r\n|   RO\r\n|' + b' ' * 16 + b'\r\n'
         b'+---ONE\r\n|   |   FIRST\r\n|   |' + b' ' * 16 + b'\r\n'
         b'|   \\---NEST\r\n\\---TWO\r\n        END.TXT\r\n' + b' ' * 25 + b'\r\n')
CASES = [
    ('tree', 0, b'.', BRANCHES.translate(GRAPHICS)),
    ('tree/a', 0, b'.', BRANCHES),
    ('tree /a', 0, b'.', BRANCHES),
    ('tree a: /A', 0, b'.', BRANCHES),
    ('tree \\ /a', 0, b'\\', BRANCHES),
    ('tree work /a /f', 0, b'WORK', FILES),
    ('tree /f/a a:\\work\\', 0, b'\\WORK', FILES),
    ('tree work/f', 0, b'WORK', FILES.translate(GRAPHICS)),
    ('tree /a work\\one', 0, b'WORK\\ONE', b'\\---NEST\r\n'),
    ('tree data /f', 0, b'DATA', EMPTY),
    ('tree work\\two /f', 0, b'WORK\\TWO', b'    END.TXT\r\n' + b' ' * 17 + b'\r\n' + EMPTY),
    ('tree work\\.. /a', 0, b'WORK\\..', BRANCHES),
    ('tree .\\work\\one\\.. /f/a', 0, b'.\\WORK\\ONE\\..', FILES),
    ('tree work\\\\one /a', 0, b'WORK\\\\ONE', b'\\---NEST\r\n'),
    ('tree work+/a /f', 0, b'WORK', FILES),
    ('tree work,/a /f', 0, b'WORK', FILES),
    ('tree , /a', 0, b'.', BRANCHES),
    ('tree work\\..\\..', 1, b'WORK\\..\\..', EMPTY),
    ('tree \\\\work', 1, b'\\\\WORK', EMPTY),
    ('tree work\\\\', 1, b'WORK\\\\', EMPTY),
    ('tree bad', 1, b'BAD', EMPTY),
    ('tree ..', 1, b'..', EMPTY),
    ('tree /f/f', 1, None, b''),
    ('tree /a /A', 1, None, b''),
    ('tree /a,/f work', 1, None, b''),
    ('tree /a +work', 1, None, b''),
    ('tree work /f,', 1, None, b''),
    ('tree /a:bad', 1, None, b''),
    ('tree work=x', 1, None, b''),
    ('tree "work"', 1, None, b''),
    ('tree ' + 'x' * 65, 1, None, b''),
    ('tree /af', 1, None, b''),
    ('tree a b', 1, None, b''),
    ('tree z:', 1, None, b''),
    ('tree/x', 1, None, b''),
    ('tree /x', 1, None, b''),
]


def boot(folder, disk, variant):
    files = reference.boot(folder, disk, variant)
    # errors go to the console even while the listing is redirected
    cells = (folder / 'screen').read_bytes()[::2]
    rows = [cells[i:i + 80].rstrip() for i in range(0, len(cells), 80)]
    expected = [b'Too many parameters - b', b'Invalid drive specification',
                b'Invalid switch - /x', b'Invalid switch -  /x']
    actual = [row for row in rows if row][-6:-2]
    if actual != expected:
        raise RuntimeError(f'{variant} unexpected tree diagnostics {actual!r}')
    return files


def exercise(folder):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    subprocess.run(['mlabel', '-i', disk, '::TREE TEST'], check=True)
    for name in ('WORK', 'DATA', 'WORK/ONE'):
        subprocess.run(['mmd', '-i', disk, '::' + name], check=True)
    # place the next visible sibling in a different cluster
    for i in range(14):
        subprocess.run(['mcopy', '-i', disk, '-', f'::WORK/PAD{i}'], input=b'', check=True)
    subprocess.run(['mattrib', '-i', disk, '+h', '::WORK/PAD*'], check=True)
    for name in ('WORK/TWO', 'WORK/ONE/NEST', 'WORK/HIDDEN'):
        subprocess.run(['mmd', '-i', disk, '::' + name], check=True)
    for name in ('START.TXT', 'RO', 'ONE/FIRST', 'TWO/END.TXT', 'SECRET', 'SYSTEM'):
        subprocess.run(['mcopy', '-i', disk, '-', '::WORK/' + name], input=b'x', check=True)
    for name, flag in [('HIDDEN', '+h'), ('SECRET', '+h'), ('SYSTEM', '+s'), ('RO', '+r')]:
        subprocess.run(['mattrib', '-i', disk, flag, '::WORK/' + name], check=True)
    serial = int.from_bytes(disk.read_bytes()[39:43], 'little')
    title = (f'Directory PATH listing for Volume TREE TEST\r\n'
             f'Volume Serial Number is {serial >> 16:04X}-{serial & 65535:04X}\r\nA:').encode()
    lines = ['@echo off']
    outputs = {}
    levels = bytearray()
    for i, (command, code, path, body) in enumerate(CASES):
        name = f'T{i}.OUT'
        lines.append(f'{command}>{name}')
        outputs[name] = title + path + b'\0\r\n' + body if path else body
        for level in (1, 2):
            lines.append(f'if errorlevel {level} echo {i}-{level}>>LEVELS')
            if code >= level:
                levels += f'{i}-{level}\r\n'.encode()
    outputs['LEVELS'] = bytes(levels)
    lines += ['path a:\\', 'cd work', 'tree /a /f>\\CWD.OUT', 'cd>\\DIR.OUT',
              'cd\\', 'echo commands complete']
    outputs['CWD.OUT'] = title + b'.\0\r\n' + FILES
    outputs['DIR.OUT'] = b'A:\\WORK\r\n'
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'],
                   input=('\r\n'.join(lines) + '\r\n').encode(), check=True)
    expected = outputs
    if compare:
        expected = boot(folder, disk, 'reference')
        results = {name: data for name, data in expected.items() if name in outputs}
        failures = list(reference.differences('reference', outputs, results))
        if failures:
            raise RuntimeError('\n'.join(failures))
    failures = []
    for variant in ('native', 'assembly'):
        actual = boot(folder, disk, variant)
        if not compare:
            actual = {name: data for name, data in actual.items() if name in outputs}
        failures.extend(reference.differences(variant, expected, actual))
    if failures:
        raise RuntimeError('\n'.join(failures))
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'both ports match {source} on {len(CASES) + 1} tree listings and exit codes')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
