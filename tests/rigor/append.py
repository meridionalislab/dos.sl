"""test append parsing, the guest multiplex api and fallback path lookup."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT
from dos_services import client


def ok(command, out=b''):
    return command, 0, out, b''


def error(command, message, level=0):
    return command, level, b'', message


INVALID = error('append /?', b'Invalid switch -  /?', 1)
EMPTY = error('append', b'No Append')
COMMANDS = [
    INVALID, ok('append'), EMPTY, ok('append a:\\dir;d:go;\\last;'),
    ok('append', b'APPEND=A:\\DIR;D:GO;\\LAST;\r\n'), ok('append ;'), EMPTY,
    ok('append /X ignored'), EMPTY, ok('append /X'), ok('append /x:off /path:off'), ok('append /path:on/x:on'),
    ok('append /x /x'), ok('append /x /x:off'),
    ok('append a:\\new'), ok('append', b'APPEND=A:\\NEW\r\n'),
    ok('append ;foo'), EMPTY, ok('append abc+def'), ok('append', b'APPEND=ABC+DEF\r\n'),
]
ERRORS = [
    INVALID, ok('append /x:on'), error('append /e', b'Invalid switch -  /e'),
    error('append /x:', b'Parameter format not correct -  /x:'),
    error('append /path:', b'Parameter format not correct -  /path:'),
    error('append /path', b'Required parameter missing -  /path'),
    error('append /pa:on', b'Invalid switch -  /pa:on'),
    error('append /path:here', b'Parameter value not allowed -  /path:here'),
    error('append /x:y', b'Parameter value not allowed -  /x:y'),
    error('append /x:off /x', b'Invalid switch -  /x'),
    error('append /path:on /path:off', b'Invalid switch -  /path:off'),
    error('append abc=def', b'Invalid keyword -  abc=def'),
    error('append foo bar', b'Too many parameters -  bar'),
    ok('append', b'APPEND=FOO\r\n'),
    error('append xyz /?', b'Invalid switch -  /?'),
    ok('append', b'APPEND=XYZ\r\n'),
]
RELOAD = [
    INVALID, ok('append/X'),
    error('append/x:off', b'APPEND already installed', 252),
    error('append', b'No Append', 252),
    ('append x', 252, b'', b''), ('append', 252, b'APPEND=X\r\n', b''),
    error('append /bad', b'Invalid switch -  /bad', 252),
]
ENVIRONMENT = [
    INVALID, ok('append /e'), EMPTY, ok('append \\doc;d:more'),
    ok('echo %append%', b'\\DOC;D:MORE\r\n'),
    ok('set append=\\manual'), ok('append', b'APPEND=\\manual\r\n'),
    ok('append ;'), EMPTY, ok('echo a%append%b', b'a b\r\n'),
]


def resident(folder):
    lines = [
        '@echo off', 'apmux>before', 'append /?', 'apmux>failed',
        'append \\missing;a:\\data /x', 'apmux>one', 'append /path:off',
        'apmux>two', 'append /x:off', 'apmux>three', 'append /x /bad',
        'apmux>four', 'assign b=a', 'apmux>five', 'append ;', 'apmux>last',
        'echo commands complete',
    ]
    expected = {'BEFORE': b'absent', 'FAILED': b'absent', 'LAST': struct.pack('<HH', 0x9001, 4) + b';'}
    for key, mode in zip(('ONE', 'TWO', 'THREE', 'FOUR', 'FIVE'),
                         (0xb001, 0x9001, 0x1001, 0x9001, 0x9001)):
        expected[key] = struct.pack('<HH', mode, 4) + b'\\MISSING;A:\\DATA'
    inputs = {'AUTOEXEC.BAT': ('\r\n'.join(lines) + '\r\n').encode(),
              'APMUX.COM': client(folder, 'append_mux')}
    compare(folder, inputs, expected)


def search(folder):
    lines = [
        '@echo off', 'md data', 'md other', 'md next', 'echo R>local.dat',
        'echo D>data\\local.dat', 'echo D>data\\mark.dat', 'echo N>next\\mark.dat',
        'aptest>absent', 'append \\missing;\\data;\\next', 'type mark.dat>typed',
        'aptest>normal', 'append /path:off', 'aptest>nopath', 'append /x',
        'aptest>ext', 'append /path:on', 'aptest>extpath', 'append \\next;\\data',
        'aptest>flip', 'append ;', 'aptest>off', 'echo commands complete',
    ]
    inputs = {'AUTOEXEC.BAT': ('\r\n'.join(lines) + '\r\n').encode(),
              'APTEST.COM': client(folder, 'append_open')}
    # five opens, two fcb operations, two findfirst calls and b711h.
    absent = b'---R-' + b'\xff' * 4 + b'-MARK.DAT\x00'
    opened = b'\x00\x00\xff\xffD\\DATA\\MARK.DAT\x00'
    extended = bytes(4) + b'D\\DATA\\MARK.DAT\x00'
    expected = {
        'ABSENT': absent, 'TYPED': b'D\r\n', 'NORMAL': b'DDDRD' + opened,
        'NOPATH': b'D--RD' + opened, 'EXT': b'D--RD' + extended,
        'EXTPATH': b'DDDRD' + extended, 'OFF': absent,
        'FLIP': b'NNNRN' + bytes(4) + b'N\\NEXT\\MARK.DAT\x00',
    }
    compare(folder, inputs, expected)


def compare(folder, inputs, expected):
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
        print(f'{variant} passed APPEND on {len(expected)} paths')


if __name__ == '__main__':
    for group in (COMMANDS, ERRORS, RELOAD, ENVIRONMENT):
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='append-') as name:
            reference.utility_cases(Path(name), 'append', group)
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='append-') as name:
        resident(Path(name))
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='append-') as name:
        search(Path(name))
    print(f'both ports passed {sum(map(len, (COMMANDS, ERRORS, RELOAD, ENVIRONMENT)))} append commands')
