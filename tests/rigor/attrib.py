"""check attrib on both ports against the rebuilt release utility"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT

TOOL = ROOT / 'bin/reference/ATTRIB.EXE'
FILES = {'ONE.TXT': b'A', 'TWO.TXT': b'R', 'NONE': b'A', 'SUB/ONE.TXT': b'R',
         'SUB/NEST/LAST.TXT': b'R', 'H.TXT': b'AH', 'S.TXT': b'AS',
         'CROSS/ABCDEFGH.BIN': b'R', 'PRIVATE/SKIP.TXT': b'A'}
ONE = b'  A          A:\\TEST\\ONE.TXT\r\n'
TWO = b'  A          A:\\TEST\\TWO.TXT\r\n'
SUB = b'  A          A:\\TEST\\SUB\\ONE.TXT\r\n'
LAST = b'  A          A:\\TEST\\SUB\\NEST\\LAST.TXT\r\n'
BIN = b'  A          A:\\TEST\\CROSS\\ABCDEFGH.BIN\r\n'
TREE = LAST + SUB + ONE + TWO
CASES = [
    ('one.txt', 7, ONE),
    ('+r one.txt', 7, b''),
    ('one.txt', 7, b'  A    R     A:\\TEST\\ONE.TXT\r\n'),
    ('one.txt -a', 7, b''),
    ('one.txt', 7, b'       R     A:\\TEST\\ONE.TXT\r\n'),
    ('-r one.txt', 7, b''),
    ('one.txt', 7, b'             A:\\TEST\\ONE.TXT\r\n'),
    ('+a one.txt', 7, b''),
    ('???.txt', 7, ONE + TWO),
    ('*', 7, b'  A          A:\\TEST\\NONE\r\n'),
    ('*.txt /s', 7, TREE),
    ('/s one.txt', 7, SUB + ONE),
    (r'sub\*.txt /s', 7, LAST + SUB),
    (r'\test\*.txt', 7, ONE + TWO),
    (r'.\one.txt', 7, b'  A          A:\\TEST\\.\\ONE.TXT\r\n'),
    (r'sub\..\one.txt', 7, b'  A          A:\\TEST\\SUB\\..\\ONE.TXT\r\n'),
    ('a:one.txt', 7, ONE),
    (r'a:sub\*.txt /s', 7, LAST + SUB),
    ('o*e.txt', 7, ONE),
    ('one.txtx', 7, ONE),
    ('one.txt\t/s', 7, SUB + ONE),
    ('abcdefghx.bin /s', 7, BIN),
    ('+r -a /s *.bin', 7, b''),
    ('*.b?n /s', 7, BIN.replace(b'  A          ', b'       R     ')),
    ('+r *.txt /s -a', 7, b''),
    ('/S *.TXT', 7, TREE.replace(b'  A          ', b'       R     ')),
    ('one.txt +a -r', 7, b''),
    ('one.txt', 7, ONE),
    ('+r -r one.txt', 1, b''),
    ('-a -a one.txt', 1, b''),
    ('+h one.txt', 1, b''),
    ('one.txt two.txt', 1, b''),
    ('/s /s *.txt', 1, b''),
    ('/q *.txt', 1, b''),
    ('+r', 1, b''),
    ('', 1, b''),
    (r'absent\*.txt', 1, b''),
    ('z:*.txt', 1, b''),
    ('missing', 1, b''),
    ('one.txt', 7, ONE),
    ('one.txt.', 1, b''),
]
CURRENT = ONE + b'       R     A:\\TEST\\TWO.TXT\r\n  A          A:\\TEST\\NONE\r\n'
CASES += [
    ('.', 7, CURRENT),
    (r'sub\.', 7, b'       R     A:\\TEST\\SUB\\ONE.TXT\r\n'),
    (r'sub\..', 7, CURRENT.replace(b'TEST\\', b'TEST\\SUB\\..\\')),
    (r'a:\test\one.txt', 7, ONE),
]
ERRORS = [
    b'Parameter format not correct -', b'Parameter format not correct -',
    b'Parameter format not correct - +h', b'Invalid parameter - TWO.TXT',
    b'Parameter format not correct - /s', b'Invalid switch - /q',
    b'Required parameter missing', b'Required parameter missing',
    br'Path not found - ABSENT\*.TXT', b'Invalid drive specification - Z:*.TXT',
    b'File not found - MISSING', b'Path not found - ONE.TXT.',
]


def prepare(disk, cases):
    lines = ['@echo off', 'path a:\\', 'cd test']
    outputs = {}
    status = bytearray()
    for i, (args, code, payload) in enumerate(cases):
        name = f'R{i}.OUT'
        lines.append(f'attrib {args}>\\{name}')
        outputs[name] = payload
        for level in (code, code + 1):
            if level:
                lines.append(f'if errorlevel {level} echo {i}-{level}>>\\LEVELS')
                if code >= level:
                    status += f'{i}-{level}\r\n'.encode()
    lines += ['attrib/s one.txt>\\JOINED.OUT', 'if errorlevel 8 echo high>>\\LEVELS', 'if errorlevel 7 echo joined>>\\LEVELS',
              'cd>\\CWD.OUT', 'echo commands complete']
    outputs['JOINED.OUT'] = SUB.replace(b'  A          ', b'       R     ') + ONE
    outputs['CWD.OUT'] = b'A:\\TEST\r\n'
    outputs['LEVELS'] = bytes(status) + b'joined\r\n'
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'], input=batch, check=True)
    return outputs


def exercise(folder):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file() and TOOL.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    if compare:
        subprocess.run(['mcopy', '-o', '-i', disk, TOOL, '::ATTRIB.EXE'], check=True)
    subprocess.run(['mmd', '-i', disk, '::TEST', '::TEST/SUB', '::TEST/SUB/NEST'], check=True)
    # resume the parent search across a cluster boundary after visiting sub
    for i in range(14):
        subprocess.run(['mcopy', '-i', disk, '-', f'::TEST/PAD{i}'], input=b'', check=True)
    subprocess.run(['mattrib', '-i', disk, '+h', '::TEST/PAD*'], check=True)
    subprocess.run(['mmd', '-i', disk, '::TEST/CROSS', '::TEST/PRIVATE'], check=True)
    for name in FILES:
        subprocess.run(['mcopy', '-i', disk, '-', '::TEST/' + name], input=b'contents', check=True)
    for mode, name in [('+h', 'H.TXT'), ('+s', 'S.TXT'), ('+h', 'PRIVATE')]:
        subprocess.run(['mattrib', '-i', disk, mode, '::TEST/' + name], check=True)

    for variant in (('reference', 'native', 'assembly') if compare else ('native', 'assembly')):
        outputs = prepare(disk, CASES)
        actual = reference.boot(folder, disk, variant)
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i + 80].rstrip() for i in range(0, len(cells), 80)]
        diagnostics = [row for row in rows if row][-len(ERRORS) - 2:-2]
        if diagnostics != ERRORS:
            raise RuntimeError(f'{variant} unexpected attrib diagnostics {diagnostics!r}')
        found = {name: data for name, data in actual.items() if name in outputs}
        failures = list(reference.differences(variant, outputs, found))
        if failures:
            raise RuntimeError('\n'.join(failures))
        for name, flags in FILES.items():
            if actual['TEST/' + name] != b'contents':
                raise RuntimeError(f'{variant} changed file contents for {name}')
            attr = subprocess.check_output(['mattrib', '-i', folder / f'{variant}.img',
                                            '::TEST/' + name])
            if b''.join(attr.split()[:-1]) != flags:
                raise RuntimeError(f'{variant} unexpected flags for {name} in {attr!r}')
    source = 'rebuilt release' if compare else 'recorded results'
    print(f'both ports match {source} on {len(CASES) + 1} attrib commands and exit codes')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
