"""compare the resident code page switch and full tables with ms-dos 4."""

from hashlib import sha256
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from images import ROOT

COMMANDS = [
    ('nlsfunc /?', 0, b'', b'Invalid switch -  /?'),
    ('nlsfunc/abc', 0, b'', b'Invalid switch - /abc'),
    ('nlsfunc foo=bar', 0, b'', b'Invalid keyword -  foo=bar'),
    ('nlsfunc x y', 0, b'', b'Too many parameters - y'),
    ('nlsfunc missing', 2, b'', b'File not found - MISSING'),
    ('nlsfunc', 0, b'', b''),
    ('chcp 850', 0, b'', b'File not found'),
    ('nlsfunc missing', 2, b'', b'File not found - MISSING'),
    ('nlsfunc', 80, b'', b'NLSFUNC already installed'),
    ('chcp', 80, b'Active code page: 437\r\n', b''),
    ('nlsfunc /x', 0, b'', b'Invalid switch -  /x'),
]

# the guest reports ax, bx, dx and carry for 6602h, 6601h, 6602h.
def calls(first, active, last):
    registers = b''.join(struct.pack('<HHHB', ax, bx, 437, 255 if ax < 3 else 0)
                         for ax, bx in ((first, 850), (0x6601, active), (last, 852)))
    # the uppercase table pointer obtained before set must remain usable.
    return registers + bytes([67 if active == 850 else 128])


# the first report precedes installation. the others cover both us code
# pages. each includes the upper, filename upper and collating tables.
BEFORE = '19b61d7770f2a499ff6e906a9e7479d4cfe4807467dc8c04c23dfe8bcd9257bb'
US = '155bc2015a39dccc8ec743b8608beb265246dab27b32ae5b1721fe59c5f96876'
MULTI = '2608066b28343908ea564c807dcfe1e0294a5979c1d4a588a09c15eb959537fd'


def boot(folder, variant, commands, files):
    folder = Path(tempfile.mkdtemp(dir=folder))
    disk = folder / 'input.img'
    shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off', *commands, 'echo commands complete', '']
    sources = {'AUTOEXEC.BAT': '\r\n'.join(lines).encode('ascii'),
               'SHOW.COM': client(folder, 'country_page'),
               'SETPAGE.COM': client(folder, 'country_set'), **files}
    for name, data in sources.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    return reference.boot(folder, disk, variant)


def check(folder, variant, data, explicit):
    name = 'CUSTOM.SYS' if explicit else 'COUNTRY.SYS'
    commands = [
        'show>before', 'setpage>absent', 'nlsfunc custom.sys' if explicit else 'nlsfunc',
        'show>initial', 'md work', 'cd work', 'chcp 850', 'cd\\', 'show>relative',
        'chcp 850', 'show>changed', 'chcp 852', 'show>retained', 'chcp>page',
        'chcp 437', 'show>back', 'setpage>service', 'show>selected',
        'del ' + name, 'chcp 437', 'show>missing',
    ]
    outputs = boot(folder, variant, commands, {name: data})
    for key, expected in [('BEFORE', BEFORE), ('INITIAL', US), ('RELATIVE', US if explicit else MULTI),
                          ('CHANGED', MULTI), ('RETAINED', MULTI), ('BACK', US),
                          ('SELECTED', MULTI), ('MISSING', MULTI)]:
        report = outputs.get(key, b'')
        if len(report) != 522 or sha256(report).hexdigest() != expected:
            raise RuntimeError(f'{variant} {name} {key} bad table {len(report)} {report[:19]!r}')
    expected = {'ABSENT': calls(1, 437, 1), 'SERVICE': calls(0x3e00, 850, 2),
                'PAGE': b'Active code page: 850\r\n'}
    for key, value in expected.items():
        if outputs.get(key) != value:
            raise RuntimeError(f'{variant} {key} {outputs.get(key)!r} expected {value!r}')


def damaged(folder, variant):
    # a truncated header and a huge directory pointer must both fail
    # without changing the resident tables.
    files = {'BAD.SYS': b'\xffCOUNTRY', 'OFFSET.SYS': b'\xffCOUNTRY' + bytes(11) + b'\xff' * 4}
    outputs = boot(folder, variant, [
        'nlsfunc bad.sys', 'setpage>one', 'show>first', 'del bad.sys',
        'ren offset.sys bad.sys', 'setpage>two', 'show>second',
        'del bad.sys', 'setpage>three',
    ], files)
    for name, value in [('ONE', 1), ('TWO', 1), ('THREE', 2)]:
        if outputs.get(name) != calls(value, 437, value):
            raise RuntimeError(f'{variant} wrong error for {name} {outputs.get(name)!r}')
    for name in ('FIRST', 'SECOND'):
        if sha256(outputs.get(name, b'')).hexdigest() != US:
            raise RuntimeError(f'{variant} malformed file changed the tables')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='country-') as tmp:
        folder = Path(tmp)
        reference.utility_cases(folder, 'NLSFUNC', COMMANDS)
        for port in reference.PORTS:
            damaged(folder, port)
        print(f'both ports passed {len(COMMANDS)} nlsfunc commands and malformed file checks')
        source = ROOT / 'bin/reference/COUNTRY.SYS'
        if source.is_file():
            variants = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
            for port in variants:
                for explicit in (False, True):
                    check(folder, port, source.read_bytes(), explicit)
                print(f'{port} passed 16 complete country table reports and both code page interfaces')
        else:
            print('COUNTRY.SYS absent, archived table comparisons skipped')
