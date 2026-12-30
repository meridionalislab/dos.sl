"""compare assign parsing, status, error levels and drive aliases against dos"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT
from dos_services import client

ACTIVE = b'Original B: set to A:\r\n'
STATUS = ('assign /sta', 2, ACTIVE, b'')
RESET = ('assign /sta', 255, b'', b'')
COMMANDS = [
    ('assign /sta', 1, b'', b''),
    ('assign b=a', 7, b'', b''),
    ('ASSIGN/Status', 2, ACTIVE, b''),
    ('assign b:=a: /sta', 5, b'', b''), STATUS,
    ('assign', 5, b'', b''), RESET,
    ('assign B A', 5, b'', b''), STATUS,
    ('assign b=a a=a', 5, b'', b''), STATUS,
    ('assign b=a b=b', 5, b'', b''), RESET,
    ('assign /sta B:+A', 5, b'', b''), STATUS,
    ('assign a=a', 5, b'', b''), RESET,
    ('assign b; a', 5, b'', b''), STATUS,
    ('assign b = a', 5, b'', b''), STATUS,
    ('assign b, a', 5, b'', b''), STATUS,
    ('assign b=a,', 5, b'', b''), STATUS,
]
ERRORS = [
    ('assign b=a', 7, b'', b''),
    ('assign /?', 3, b'', b'Invalid switch -  /?'),
    ('assign /sta /status', 3, b'', b'Invalid switch - /status'),
    ('assign /sta:', 9, b'', b'Parameter format not correct -  /sta:'),
    ('assign /sta:x', 9, b'', b'Parameter format not correct -  /sta:x'),
    ('assign b', 10, b'', b'Invalid parameter -  b'),
    ('assign b=', 10, b'', b'Invalid parameter -  b='),
    ('assign z=x', 10, b'', b'Invalid parameter -  z='),
    ('assign b=c', 10, b'', b'Invalid parameter -  b=c'),
    ('assign ab=', 8, b'', b'Parameter value not allowed -  ab='),
    ('assign b=xx', 8, b'', b'Parameter value not allowed - xx'),
    ('assign b,,a', 2, b'', b'Required parameter missing - ,'),
    ('assign =b=a', 2, b'', b'Required parameter missing -  ='),
    ('assign b=b b=c', 10, b'', b'Invalid parameter - b=c'), STATUS,
    ('assign b=b /?', 3, b'', b'Invalid switch - /?'), STATUS,
    ('assign b=b, c=a', 10, b'', b'Invalid parameter -  c='), STATUS,
]


def drive_map(folder):
    # a guest receives the live 26-byte table through es:0103h. the original
    # handler stays installed after a reset, even with no active aliases.
    lines = [
        '@echo off', 'mapping>before', 'assign b:=a:', 'mapping>table',
        'graftabl 850', 'b:mapping>after', 'graftabl /sta>font',
        'echo mapped>b:alias.txt', 'type b:alias.txt>read.txt',
        'b:', 'cd>cwd', 'cd a:>other', 'a:', 'cd b:>logical',
        'assign', 'mapping>reset', 'echo commands complete',
    ]
    table = bytes([1, 1, *range(3, 27)]) + b'mark'
    expected = {
        'BEFORE': b'absent', 'TABLE': table, 'AFTER': table,
        'FONT': b'Active Code Page: 850\r\n', 'ALIAS.TXT': b'mapped\r\n',
        'READ.TXT': b'mapped\r\n', 'CWD': b'B:\\\r\n', 'OTHER': b'A:\\\r\n',
        'LOGICAL': b'B:\\\r\n', 'RESET': bytes(range(1, 27)),
    }
    inputs = {
        'AUTOEXEC.BAT': ('\r\n'.join(lines) + '\r\n').encode(),
        'MAPPING.COM': client(folder, 'drive_map'), 'MARK.DAT': b'mark',
    }
    variants = reference.PORTS
    if reference.REFERENCE.is_file():
        variants = ('reference', *variants)
    for variant in variants:
        disk = folder / 'input.img'
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        for name, body in inputs.items():
            subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=body, check=True)
        result = reference.boot(folder, disk, variant)
        found = {name: data for name, data in result.items() if name in expected}
        if failures := list(reference.differences(variant, expected, found)):
            raise RuntimeError('\n'.join(failures))
        print(f'{variant} passed guest and shell drive mapping with both residents')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='assign-') as name:
        drive_map(Path(name))
    for group in (COMMANDS, ERRORS):
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='assign-') as name:
            reference.utility_cases(Path(name), 'assign', group)
    print(f'both ports passed {len(COMMANDS) + len(ERRORS)} assign commands')
