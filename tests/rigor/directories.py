"""command directory operations, parser diagnostics and lexical path translation."""

from pathlib import Path
import shutil
import tempfile

import reference
from system import put, screen

DRIVE = 'Invalid drive specification'
MISSING = 'Required parameter missing'
EXISTS = 'Directory already exists'
CREATE = 'Unable to create directory'
BAD = 'Invalid directory'
REMOVE = 'Invalid path, not directory,\nor directory not empty'
CURRENT = 'Attempt to remove current directory - '
SWITCH = 'Invalid switch - '
EXTRA = 'Too many parameters - '
DENIED = 'Access denied  - '
FILE = 'File not found - '
PATH = 'Path not found - '
ROOT = b'A:\\\r\n'
ORIGINAL = reference.REFERENCE.is_file()


def translated(arg, result):
    return 'truename' + (' ' + arg if arg else ''), ('\r\nA:' + result + '\r\n').encode()


GROUPS = [
    ([
        ('md', MISSING), ('md test', ''), ('mkdir test', EXISTS),
        ('md autoexec.bat', CREATE), (r'md test\no\item', CREATE),
        (r'md z:\test', DRIVE), ('md /?', SWITCH + ' /?'), ('md/?', SWITCH + '/?'),
        ('md aa bb', EXTRA + 'bb'), ('md .', CREATE), ('md ..', CREATE),
        ('md \\', CREATE), ('md test2\\', CREATE), ('md *', CREATE),
        (r'md \missing\..\child', ''), ('md test:foo', CREATE),
    ], {'TEST', 'CHILD'}),
    ([
        ('md test', ''), (r'md test\low', ''), ('rd', MISSING),
        (r'rd test\missing', REMOVE), ('rd autoexec.bat', REMOVE),
        ('rmdir test', REMOVE), ('rd .', CURRENT + '.'), ('rd ..', REMOVE),
        ('rd \\', CURRENT + '\\'), (r'rd z:\xxx', DRIVE), ('rd test low', EXTRA + 'low'),
        ('rd test\\low\\', REMOVE), ('rd /d', SWITCH + ' /d'), ('rd *', CURRENT + '*'),
        (r'rd test\low', ''), ('rd test', ''),
    ], set()),
    ([
        ('cd z:', DRIVE), (r'cd z:\missing', DRIVE), ('cd', ROOT), ('cd ..', BAD),
        ('cd .', ''), ('cd /?', SWITCH + ' /?'), ('cd autoexec.bat', DENIED + 'AUTOEXEC.BAT'),
        ('cd no path', EXTRA + 'path'), ('cd xyz', BAD), ('md test', ''),
        ('cd test\\', BAD), ('cd test', ''), ('chdir a:', b'A:\\TEST\r\n'),
        ('rd .', CURRENT + '.'), ('rd ..', REMOVE), (r'rd \test', CURRENT + r'\TEST'),
        (r'rd ..\test', CURRENT + r'..\TEST'), ('cd\\', ''), ('cd..', BAD), ('cd', ROOT),
    ], {'TEST'}),
    ([
        (r'md\test', ''), (r'cd\test', ''), ('cd', b'A:\\TEST\r\n'), ('cd\\', ''),
        ('md x=y', 'Invalid keyword -  x=y'), ('md aaa,bbb', EXTRA + 'bbb'),
        ('md ccc+ddd', EXTRA + 'ddd'), ('md eee;fff', EXTRA + 'fff'),
        ('md "qqq"', 'Parameter format not correct -  "qqq"'),
        ('md    /aww', SWITCH + '    /aww'), ('md baz /q', SWITCH + '/q'),
        ('md yes no why', EXTRA + 'no'), ('cd z: foo', DRIVE),
        ('rd nom*', CURRENT + 'NOM*'), ('md longfilename.abcdef', ''),
        ('cd longfile.abc', ''), ('cd', b'A:\\LONGFILE.ABC\r\n'), ('cd\\', ''),
    ], {'TEST', 'LONGFILE.ABC'}),
    ([
        translated('', '\\'), translated('a:', '\\'), translated('a:foo', r'\FOO'),
        translated(r'a:new\hi.txt', r'\NEW\HI.TXT'), translated('*.foo', r'\????????.FOO'),
        translated(r'a:\test\..', '\\'), (r'truename a:\..', PATH + r'A:\..'),
        ('truename z:\\', DRIVE), translated('.\\', '\\'), ('truename ..', PATH + '..'),
        ('truename /?', SWITCH + ' /?'), ('truename foo bar', EXTRA + 'bar'),
        translated('NUL', '/NUL'), translated(r'missing\*.*', r'\MISSING\????????.???'),
        translated('longfilename.abcdef', r'\LONGFILE.ABC'),
        translated(r'a:\foo\\bar', r'\FOO\BAR'), translated(r'\nul', r'\NUL'),
    ], set()),
    ([
        translated('foo\\', '\\FOO\\'), ('truename foo.bar.txt', FILE + 'FOO.BAR.TXT'),
        translated('a:con', '/CON'), translated('con.txt', '/CON.TXT'),
        translated(r'.\nul', r'\NUL'), translated(r'foo\nul.txt', r'\FOO\NUL.TXT'),
        translated('aux', '/AUX'), ('truename foo:bar', FILE + 'FOO:BAR'),
        translated('*', r'\????????'), translated('a*z.p*q', r'\A???????.P??'),
        ('truename ab..cd', FILE + 'AB..CD'), ('truename .foo', FILE + '.FOO'),
        (r'truename .\..', PATH + r'.\..'), translated('a:b.', r'\B'),
        translated('a:*.abc', r'\????????.ABC'),
    ], set()),
]


def run(cases, folders):
    lines = ['@echo off', 'code.com', 'echo directory tests']
    errors = [b'directory tests']
    outputs = {}
    for i, (command, result) in enumerate(cases):
        lines.extend([fr'{command}>a:\g{i}', fr'if errorlevel 8 echo high {i}>>a:\fail',
                      fr'if not errorlevel 7 echo low {i}>>a:\fail'])
        outputs[f'G{i}'] = result if isinstance(result, bytes) else b''
        if isinstance(result, str):
            errors.extend(result.encode().splitlines())
    lines.append('echo commands complete')
    with tempfile.TemporaryDirectory() as name:
        work = Path(name)
        for port in (('reference', *reference.PORTS) if ORIGINAL else reference.PORTS):
            disk = work / 'source.img'
            shutil.copyfile(reference.REFERENCE if port == 'reference' else reference.ROOT / 'bin/disk.img', disk)
            put(disk, 'CODE.COM', bytes.fromhex('b8 07 4c cd 21'))
            put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
            actual = reference.boot(work, disk, port)
            if actual.get('FAIL'):
                raise RuntimeError(f'{port} status changed {actual["FAIL"]!r}')
            if screen(work)[-len(errors)-2:-2] != errors:
                raise RuntimeError(f'{port} diagnostic mismatch {screen(work)!r}, expected {errors!r}')
            for key, data in outputs.items():
                if data != actual.get(key):
                    raise RuntimeError(f'{port} {key} expected {data!r}, got {actual.get(key)!r}')
            found = {name for name, value in actual.items() if value is None}
            if found != folders:
                raise RuntimeError(f'{port} directories {found!r}, expected {folders!r}')
            print(f'{port} passed {len(cases)} directory commands')


if __name__ == '__main__':
    if not ORIGINAL:
        print('original COMMAND comparisons skipped because the archive is absent')
    for group in GROUPS:
        run(*group)
