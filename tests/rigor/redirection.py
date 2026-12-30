"""command resolves external names before it opens redirected files."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from chkdsk import Volume
from images import ROOT
from system import put, screen

BAD = b'Bad command or file name'
CREATE = b'File creation error'
MISSING = b'File not found'
DENIED = b'Access denied'
DRIVE = b'Invalid drive specification'
KEPT = b'kept\r\n'
AGAIN = b'again\r\n'

# check the order of errors, especially when the input is missing too.
# a value of none in the expected tree denotes a directory.
GROUPS = [
    (['echo kept>keep', 'echo again>app', 'notthere>new', 'notthere>keep',
      'notthere>>app', 'notthere>>newapp', 'notthere>nul', r'notthere>missing\bad',
      'notthere<missing>missing2', 'notthere<code.com>empty', 'notthere>out.com'],
     [BAD] * 9, {'KEEP': KEPT, 'APP': AGAIN}),
    (['echo kept>keep', 'echo again>app', 'call notthere>new', 'call notthere>keep',
      'call notthere>>app', 'call notthere>>newapp', 'call notthere>nul',
      r'call notthere>missing\bad', 'call notthere<missing>missing2',
      'code.txt>empty', 'echo!>t0', 'echo?>t1', 'break!>t2', 'echo/foo>t3'],
     [BAD] * 5 + [CREATE, MISSING] + [BAD] * 4,
     {'KEEP': b'', 'APP': AGAIN, 'NEW': b'', 'NEWAPP': b'', 'T3': b'foo\r\n'}),
    (['echo kept>keep', 'echo again>app', 'if 1==1 notthere>new',
      'if 1==1 notthere>keep', 'if 1==2 notthere>>app', 'if 1==2 notthere>>newapp',
      'if 1==1 notthere>nul', 'echo kept|notthere>p', 'echo end>finish',
      'notthere>q.com', 'echo kept>k', 'k>ku'],
     [BAD] * 6, {'KEEP': b'', 'APP': AGAIN, 'NEW': b'', 'NEWAPP': b'',
                 'P': b'', 'FINISH': b'end\r\n', 'K': KEPT}),
    (['echo kept>keep', 'md temp', r'echo kept>temp\file', 'echo foo>temp',
      'echo foo>>temp', r'echo foo>temp\other\file', r'echo foo<missing\file>q',
      'echo foo<temp>r', 'echo foo<missing>t', r'echo foo>z:\bad',
      'echo end>finish', 'code>code.out', 'code<nope>missing', r'z:\code>out', 'type keep>nul'],
     [CREATE, DENIED, CREATE, b'Path not found', DENIED, MISSING, CREATE, MISSING, DRIVE],
     {'KEEP': KEPT, 'TEMP': None, 'TEMP/FILE': KEPT, 'CODE.OUT': b'', 'FINISH': b'end\r\n'}),
    (['echo kept>keep', 'echo .>data.txt', 'data.txt>res', 'md test.com',
      'test>new', 'echo stale>new2', 'test.com>new2', 'echo text>bad',
      'bad.exe<missing>first', 'echo kept<keep>>keep', 'echo file>keep1',
      'notthere>>no', 'code>>code.out', 'path a:\\', 'code>code1', 'code.com>code2'],
     [BAD] * 3, {'KEEP': KEPT + b'kept \r\n', 'KEEP1': b'file\r\n', 'DATA.TXT': b'.\r\n',
                 'TEST.COM': None, 'NEW': DENIED + b' \r\n', 'NEW2': DENIED + b' \r\n',
                 'BAD': b'text\r\n', 'CODE.OUT': b'', 'CODE1': b'', 'CODE2': b''}),
]

APPEND = (
    ['echo yep>>a', 'echo y>>b', 'echo fresh>>c', 'echo off>>d', 'one>>e', 'one>>f',
     'one>>g', 'one>>h', 'echo ok>>j', 'echo t>>k', 'echo x>>r', 'echo z>r',
     'echo x>>s', 'echo z>s', 'echo x>>l', 'echo z>l', r'echo foo<z:\no>u',
     'z:>z1', 'z:file>z2', r'z:\file>z3', r'notthere>z:\file', 'echo mixed<CoN>>foo',
     'echo mixed>bar<CoN', 'echo mixed>>baz <CoN', 'echo mixed<CoN >>quux'],
    [DENIED, CREATE, CREATE, CREATE, b'Path not found', DRIVE, DRIVE, DRIVE, BAD],
    {'A': b'aayep\r\n', 'B': b'y\r\n', 'C': b'\x1afresh\r\n', 'D': b'preserve\x1a',
     'E': b'one+', 'F': b'one+', 'G': b'+', 'H': b'+', 'J': b'a\x1abok\r\n',
     'K': b'k'*511 + b't\r\n', 'R': b'keepR', 'S': b'keepSx\r\n', 'L': b'keepLx\r\n',
     'FOO': b'mixed \r\n', 'BAR': b'mixed \r\n', 'BAZ': b'mixed \r\n', 'QUUX': b'mixed \r\n'})
INITIAL = {'A': b'aa\x1a', 'B': b'\x1a', 'C': b'\x1a\x1a', 'D': b'preserve\x1a',
           'E': b'one\x1a', 'F': b'one', 'G': b'', 'H': b'\x1a', 'J': b'a\x1ab',
           'K': b'k'*511 + b'\x1a', 'R': b'keepR', 'S': b'keepS', 'L': b'keepL'}


def run(folder, variant, commands, errors, expected, append=False):
    disk = folder / 'start.img'
    shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off', 'code.com', 'echo begin']
    for i, line in enumerate(commands):
        lines.extend([line, f'if errorlevel 8 echo high {i}>>fail', f'if not errorlevel 7 echo low {i}>>fail'])
    lines.extend(['echo commands complete', ''])
    put(disk, 'AUTOEXEC.BAT', '\r\n'.join(lines).encode())
    put(disk, 'CODE.COM', bytes.fromhex('b8 07 4c cd 21'))
    # write one plus via dos ah=02, then terminate with the same status.
    put(disk, 'ONE.COM', bytes.fromhex('b2 2b b4 02 cd 21 b8 07 4c cd 21'))
    baseline = subprocess.check_output(['mdir', '-a', '-b', '-i', disk, '::/']).decode().splitlines()
    existing = {name.split('/')[-1] for name in baseline}
    if append:
        for name, value in INITIAL.items():
            put(disk, name, value)
        for name, flag in zip('RSL', 'rsh'):
            subprocess.run(['mattrib', '-i', disk, '+' + flag, '::' + name], check=True)
    tree = reference.boot(folder, disk, variant)
    output = {k: v for k, v in tree.items() if k not in existing}
    diff = list(reference.differences(variant, {**expected, 'FAIL': b''}, output))
    assert not diff, diff
    actual = screen(folder)
    assert actual[actual.index(b'begin')+1:-2] == errors, (variant, actual, errors)
    if append:
        volume = Volume(folder / (variant + '.img'), 12)
        for name, flag in zip('RSL', [1, 4, 2]):
            pos = volume.entry(name.encode().ljust(11))
            assert volume.buf[pos+11] & 7 == flag, (variant, name, volume.buf[pos+11])
    print(f'{variant} passed {len(commands)} redirect commands, file effects and status checks')


if __name__ == '__main__':
    variants = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
    if not reference.REFERENCE.is_file():
        print('original COMMAND comparisons skipped because the archive is absent')
    for case in [*GROUPS, APPEND]:
        with tempfile.TemporaryDirectory() as work:
            for variant in variants:
                run(Path(work), variant, *case, append=case is APPEND)
