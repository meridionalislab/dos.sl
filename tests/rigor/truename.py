"""int 21h ah=60h results, errors, overlapping buffers and output limits."""

from pathlib import Path
import shutil
import struct
import tempfile

import reference
from dos_services import client
from system import put

# strings without a leading backslash are relative to the selected directory.
# integers are dos errors. names beginning with slash denote character devices.
NAMES = [
    ('', 2), ('a:', 2), ('c:', 2), ('z:bad', 3), ('1:foo', 3), ('[:aaa', 3),
    ('.', ''), ('...', 2), ('a:/new/file.txt', r'\NEW\FILE.TXT'), ('A:aaa', 'AAA'),
    ('FOO.BAR.TXT', 2), ('foo:bar', 2), ('lpt1:', 2), ('NUL', '/NUL'),
    ('a:con.txt', '/CON.TXT'), ('aux', '/AUX'), ('COM1', '/COM1'), ('com2', '/COM2'),
    ('con', '/CON'), ('com4', '/COM4'), ('com5', 'COM5'), ('clock$', '/CLOCK$'),
    ('a?b*xyz.*', 'A?B?????.???'), ('*.exe', '????????.EXE'), (r'A:.\nul', 'NUL'),
    (r'\new\more.txt', r'\NEW\MORE.TXT'), (r'\abc\..\def', r'\DEF'), ('abc\\', 'ABC\\'),
    ('alpha.beta', 'ALPHA.BET'), ('longnameZ.extX', 'LONGNAME.EXT'), (r'a\..', ''),
    (r'one\.\three', r'ONE\THREE'), ('file x.doc', 'FILE X.DOC'), ('abc.', 'ABC'),
    ('a..b', 2), (r'abcdef.txt\child', r'ABCDEF.TXT\CHILD'), (r'..\..\no', 3),
    ('abc=def', 2), ('x,y', 2), ('hi+bye', 2), ('x[foo]', 2), (r'*\abc', 3),
    (r'?\a', 3), ('a' * 127, 'AAAAAAAA'), (r'\\server\file', r'\\SERVER\FILE'),
    (r'a:\\name', r'\\NAME'), (r'a:\..', 3), (r'a:..\..', 3),
    (r'\test', r'\TEST'), (r'\testa', r'\TESTA'), (r'\test\here', r'\TEST\HERE'),
    (r'\test\..', '\\'), (r'\test.', r'\TEST'), (' foo ', 2),
    ('x  y  .  f', 'X  Y.  F'), ('foo. ', 'FOO'), ('a b', 'A B'),
    ('a  .txt', 'A.TXT'), ('foo bar abc', 'FOO BAR'), ('foo.abc.xyz', 2),
    ('abc.xyz.', 2), (r'a..b\foo', 3), (r'foo*\..', ''), ('*\\', '????????\\'),
    (r'\\HOST\name\xyz', r'\\HOST\NAME\XYZ'), (r'\\h\a?\b', 3),
    (r'\\longservername\longfilename.extabcd', r'\\LONGSERVERNAME\LONGFILE.EXT'),
    (r'\\.', r'\\.'), ('\\\\', '\\\\'), (r'X:\\name', r'\\NAME'),
    (r'a:\x\.', r'\X'), ('a:\\x\\..\\', '\\'), ('a:\\..\\', 3),
    ('a:\\foo  ', r'\FOO'), ('aaa#', 'AAA#'), (r'foo\bar:', 2),
    ('\\' + 'x\\' * 61 + 'aa', '\\' + 'X\\' * 61 + 'AA'),
]
# these two expand past the caller's 128 bytes on the original release.
# only the ports must refuse them without changing the sentinel bytes.
TOO_LONG = [('x\\' * 62 + 'aa', 2), ('x\\' * 63 + 'b', 2)]


def report(arg, result, sub, overlap):
    before = ((arg.encode().ljust(128, b'\0') if overlap else b'') + b'\xa5' * 130)[:130]
    if isinstance(result, int):
        return struct.pack('<HB', result, 1) + before
    if result.startswith('\\\\'):
        ax = 0x3a00 if arg[1:2] == ':' else 0
        text = result
    elif result.startswith('/'):
        ax = 0x3a2f
        text = 'A:' + result
    else:
        cwd = 'A:\\TEST' if sub else 'A:\\'
        text = ('A:' + result if result.startswith('\\') else
                (cwd.rstrip('\\') + '\\' + result if result else cwd))
        match = not sub or text == cwd or text.startswith(cwd + '\\')
        ax = ord(cwd[-1]) if match else 0
    data = text.encode() + b'\0'
    assert len(data) <= 128
    return struct.pack('<HB', ax, 0) + data + before[len(data):]


def exercise(port, sub):
    cases = NAMES + [('..', '\\' if sub else 3), ('./../abc', r'\ABC' if sub else 3),
                     (r'q\..\..', '\\' if sub else 3)]
    if port != 'reference':
        cases += TOO_LONG
    with tempfile.TemporaryDirectory() as name:
        work = Path(name)
        disk = work / 'source.img'
        shutil.copyfile(reference.REFERENCE if port == 'reference' else reference.ROOT / 'bin/disk.img', disk)
        put(disk, 'QUERY.COM', client(work, 'truename'))
        put(disk, 'LIST', b''.join(arg.encode().ljust(128, b'\0') for arg, _ in cases))
        put(disk, 'AUTOEXEC.BAT', b'@echo off\r\n' + (b'md test\r\ncd test\r\n' if sub else b'') +
            b'a:\\query.com<a:\\list>a:\\report\r\na:\\query.com same<a:\\list>a:\\overlap\r\n'
            b'cd\\\r\necho commands complete\r\n')
        files = reference.boot(work, disk, port)
        for key in ('REPORT', 'OVERLAP'):
            data = files[key]
            if len(data) != 133 * len(cases):
                raise RuntimeError(f'{port} {key} has {len(data)} bytes')
            for i, (arg, want) in enumerate(cases):
                actual = data[133*i:133*i+133]
                expected = report(arg, want, sub, key == 'OVERLAP')
                if actual != expected:
                    pos = next(i for i, (a, b) in enumerate(zip(actual, expected)) if a != b)
                    raise RuntimeError(f'{port} {key} sub={sub} {arg!r} at byte {pos}, '
                                       f'expected {expected[pos:pos+12]!r}, got {actual[pos:pos+12]!r}')
        print(f'{port} passed {2 * len(cases)} guest name translations with subdirectory={sub}')


if __name__ == '__main__':
    if not reference.REFERENCE.is_file():
        print('original name translation comparisons skipped because the archive is absent')
    for variant in (('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS):
        for nested in (False, True):
            exercise(variant, nested)
