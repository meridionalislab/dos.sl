"""check comp output and prompts on both ports against dos 4.00"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT, receive, guest_ram

# straddle a sector and the original small and large buffer boundaries
OFFSETS = (511, 512, 1023, 1024, 61439, 61440, 65535, 65536, 122880)
SWAP = b'0' * 122880 + b'\x1a'
SWAP2 = bytearray(SWAP)
for offset in OFFSETS:
    SWAP2[offset] = 49

FILES = {
    'NO': b'n',
    'TRY': b'xn',
    'RETRY': b'yFoo\rBar\rn',
    'RETRY2': b'yFoo Alt\rBar\rn',
    'NAMES': b'Foo\rBar\rn',
    'TOGETHER': b'Foo Alt\rn',
    'SINGLE': b'Bar\rn',
    'CRLF': b'Foo\r\nBar\r\nn\r\n',
    'FOO': b'1234\x1a',
    'BAR': b'1234\x1a',
    'EMPTY': b'',
    'UNMARKED': b'a',
    'ONE.SRC': b'aBC\r\n',
    'ONE.DST': b'aBC\r\n',
    'TWO.SRC': b'ABC\r\n',
    'TWO.DST': b'ABC\r\n',
    'DIR/ONE.SRC': b'aBC\r\n',
    'DIR/TWO.SRC': b'ABC\r\n',
    'SECOND/ONE.SRC': b'1234',
    'MANY': b'0' * 12,
    'OTHER': b'1' * 12,
    'RAW': bytes([0, 5, 11, 0xfe, 255, 26]),
    'ALT': bytes([9, 7, 10, 0xfb, 0, 25]),
    'TAIL': b'12\x1a4\x1a',
    'STOP': b'12\x1a5\x1b',
    'FULL': b'x' * 61439 + b'\x1a',
    'LARGE': b'x' * 65536 + b'\x1a',
    'LARGE2': b'x' * 65536 + b'\x1b',
    'SWAP': SWAP,
    'SWAP2': bytes(SWAP2),
    'TENSRC': b'0' * 61441,
    'TENDST': b'1' * 9 + b'0' * 61431 + b'1',
    'LEVELS': b'',
}
MORE = b'Compare more files (Y/N) ?'
NO = b'n\r\n'
OK = b'Files compare OK\r\n'
EOF = b'EOF mark not found\r\n'
SIZE = b'Files are different sizes\r\n'
TEN = b'10 Mismatches - ending compare\r\n'


def header(first, second):
    return f'\r\n\r\nA:{first} and A:{second}\r\n\r\n'.encode()


def mismatch(offset, first, second):
    return (f'Compare error at OFFSET {offset:X}\r\n'
            f'File 1 = {first:X}\r\nFile 2 = {second:X}\r\n').encode()


def binary(first, second):
    return b''.join(mismatch(i, a, b) for i, (a, b) in enumerate(zip(FILES[first], FILES[second])))


EQUAL = header('FOO', 'BAR') + OK
DIFFER = header('ONE.SRC', 'TWO.SRC') + mismatch(0, 97, 65) + EOF
BY_EXT = b''.join(header(name + '.SRC', name + '.DST') + EOF + OK for name in ('ONE', 'TWO'))
BY_DIR = b''.join(header(name + '.SRC', 'DIR\\' + name + '.SRC') + EOF + OK for name in ('ONE', 'TWO'))
CASES = [
    ('foo bar', EQUAL + NO),
    ('foo , bar', EQUAL + NO),
    (',bar<names', b'Foo\rBar\r' + EQUAL + NO),
    (',z:bar<names', b''),
    (',,<names', b'Foo\rBar\r' + EQUAL + NO),
    ('foo,,<single', b'Bar\r' + EQUAL + NO),
    ('foo,bar,', EQUAL + NO),
    ('empty empty', header('EMPTY', 'EMPTY') + EOF + OK + NO),
    ('foo unmarked', header('FOO', 'UNMARKED') + SIZE + NO),
    ('one.src two.src', DIFFER + NO),
    ('a:one.src a:two.src', DIFFER + NO),
    ('one.src,two.src', DIFFER + NO),
    ('one.src;two.src', DIFFER + NO),
    ('one.src+two.src', DIFFER + NO),
    ('raw alt', header('RAW', 'ALT') + binary('RAW', 'ALT') + NO),
    ('alt raw', header('ALT', 'RAW') + binary('ALT', 'RAW') + EOF + NO),
    ('tail stop', header('TAIL', 'STOP') + mismatch(3, 52, 53) + mismatch(4, 26, 27) + NO),
    ('many other', header('MANY', 'OTHER') + b''.join(mismatch(i, 48, 49) for i in range(10)) + TEN + NO),
    ('full full', header('FULL', 'FULL') + EOF + OK + NO),
    ('large large2', header('LARGE', 'LARGE2') + mismatch(65536, 26, 27) + EOF + NO),
    ('large2 large', header('LARGE2', 'LARGE') + mismatch(65536, 27, 26) + NO),
    ('swap swap2', header('SWAP', 'SWAP2') + b''.join(mismatch(i, SWAP[i], 49) for i in OFFSETS) + NO),
    ('swap2 swap', header('SWAP2', 'SWAP') + b''.join(mismatch(i, 49, SWAP[i]) for i in OFFSETS) + EOF + NO),
    ('tensrc tendst', header('TENSRC', 'TENDST')
                      + b''.join(mismatch(i, 48, 49) for i in (*range(9), 61440)) + TEN + NO),
    ('*.src *.dst', BY_EXT + NO),
    ('???.src ???.dst', BY_EXT + NO),
    ('*.src dir', BY_DIR + NO),
    ('*.src dir\\', BY_DIR + NO),
    (r'*.src dir\*.src', BY_DIR + NO),
    ('one.src ?n?.dst', header('ONE.SRC', 'ONE.DST') + EOF + OK + NO),
    (r'one.src dir\???.s?c', header('ONE.SRC', r'DIR\ONE.SRC') + EOF + OK + NO),
    ('dir dir', b''.join(header(path, path) + EOF + OK for path in (r'DIR\ONE.SRC', r'DIR\TWO.SRC')) + NO),
    (r'dir\*.* second', header(r'DIR\ONE.SRC', r'SECOND\ONE.SRC') + SIZE
                       + header(r'DIR\TWO.SRC', r'SECOND\TWO.SRC') + NO),
    ('one.src a:', header('ONE.SRC', 'ONE.SRC') + EOF + OK + NO),
    ('one.src a:\\', header('ONE.SRC', r'\ONE.SRC') + EOF + OK + NO),
    (r'one.src .\two.src', header('ONE.SRC', r'.\TWO.SRC') + mismatch(0, 97, 65) + EOF + NO),
    (r'a:\foo a:\bar', header(r'\FOO', r'\BAR') + OK + NO),
    ('foo bar<try', EQUAL + b'x\r\n' + NO),
    ('foo bar<retry', EQUAL + b'y\r\nFoo\rBar\r' + EQUAL + NO),
    ('foo bar<retry2', EQUAL + b'y\r\nFoo Alt\rBar\r' + EQUAL + NO),
    ('<names', b'Foo\rBar\r' + EQUAL + NO),
    ('<together', b'Foo Alt\r' + header('FOO', 'FOO') + OK + NO),
    ('foo<single', b'Bar\r' + EQUAL + NO),
    ('<crlf', b'Foo\rBar\r' + EQUAL + b'\n\r\n' + NO),
    ('absent foo', NO),
    ('foo absent', header('FOO', 'ABSENT') + NO),
    (r'missing\foo bar', NO),
    (r'bar missing\foo', header('BAR', r'MISSING\FOO') + NO),
    ('z:anything foo', b''),
]
# the parser accepts no switches in this release
REFUSED = [
    ('foo bar /a', b'Invalid switch - /a'),
    ('foo bar /d', b'Invalid switch - /d'),
    ('foo bar /l', b'Invalid switch - /l'),
    ('foo bar /c', b'Invalid switch - /c'),
    ('foo bar /n=3', b'Invalid switch - /n=3'),
    ('/q', b'Invalid switch - /q'),
    ('foo bar other', b'Too many parameters - other'),
    ('foo=bar', b'Invalid keyword - foo=bar'),
    ('"foo" bar', b'Parameter format not correct - "foo"'),
    (',foo bar', b'Too many parameters - bar'),
    ('foo,,bar', b'Too many parameters - bar'),
    ('foo;;bar', b'Parameter format not correct - ;bar'),
    ('foo++bar', b'Parameter format not correct - +bar'),
    ('=foo bar', b'Invalid keyword - =foo'),
    (';foo bar', b'Parameter format not correct - ;foo'),
    ('+foo bar', b'Parameter format not correct - +foo'),
    ('foo ;bar', b'Parameter format not correct - ;bar'),
    ('foo +bar', b'Parameter format not correct - +bar'),
    ('foo , ,bar', b'Too many parameters - bar'),
    ('foo,   /c', b'Invalid switch - /c'),
]


def run_batch(folder, refused):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off']
    outputs = dict(FILES)
    status = bytearray()
    for i, (args, response) in enumerate(REFUSED if refused else CASES):
        name = f'R{i}.OUT'
        source = '' if '<' in args else '<no'
        separator = '' if args.startswith('=') else ' '
        lines.append(f'comp{separator}{args}{source}>{name}')
        outputs[name] = b'' if refused else response
        for level in (1, 2):
            lines.append(f'if errorlevel {level} echo {i}-{level}>>LEVELS')
            if refused and level == 1:
                status += f'{i}-{level}\r\n'.encode()
    outputs['LEVELS'] = bytes(status)
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    subprocess.run(['mmd', '-i', disk, '::DIR', '::SECOND'], check=True)
    for name, data in {**FILES, 'AUTOEXEC.BAT': batch}.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)

    for variant in (('reference', 'native', 'assembly') if compare else ('native', 'assembly')):
        actual = reference.boot(folder, disk, variant)
        found = {name: data for name, data in actual.items() if name in outputs}
        failures = list(reference.differences(variant, outputs, found))
        if failures:
            raise RuntimeError('\n'.join(failures))
        screen = (folder / 'screen').read_bytes()[::2]
        rows = [screen[i:i+80].rstrip() for i in range(0, 2000, 80)]
        errors = [b'File not found - A:ABSENT', MORE, b'File not found - A:ABSENT', MORE,
                  b'Invalid path - A:MISSING\\FOO', MORE, b'Invalid path - A:MISSING\\FOO', MORE,
                  b'Invalid drive specification']
        if refused:
            errors = [error for args, error in REFUSED]
        messages = [row for row in rows if row][-len(errors)-2:-2]
        if messages != errors:
            raise RuntimeError(f'{variant} unexpected diagnostics {messages!r}')


def exercise(folder):
    run_batch(folder, False)
    errors = folder / 'errors'
    errors.mkdir()
    run_batch(errors, True)
    source = 'MS-DOS 4.00' if reference.REFERENCE.is_file() else 'recorded results'
    print(f'both ports match {source} on {len(CASES) + len(REFUSED)} comp commands and exit codes')


def interactive(folder, variant):
    disk = folder / f'{variant}-console.img'
    shutil.copyfile(ROOT / 'bin/disk.img', disk)
    for name in ('FOO', 'BAR', 'EMPTY'):
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=FILES[name], check=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-initrd', disk, '-display', 'none',
            '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    first = b'\r\n\r\nEnter primary filename\r\n'
    second = b'\r\n\r\nEnter 2nd filename or drive id\r\n'
    cases = [
        (b'comp foo bar\r', b'comp foo bar\r\n' + EQUAL + MORE),
        (b'x', b'x\r\n\r\n' + MORE),
        (b'y', b'y\r\n\r\n' + first),
        (b'foo\r', b'foo\r' + second),
        (b'bar\r', b'bar\r' + EQUAL + MORE),
        (b'n', b'n\r\n\r\nA>'),
        (b'comp absent foo\r', b'comp absent foo\r\n\r\n\r\nFile not found - A:ABSENT\r\n' + MORE),
        (b'N', b'N\r\n\r\nA>'),
        (b'comp foo bar<empty\r', b'comp foo bar<empty\r\n' + EQUAL + MORE + b'A>'),
        (b'comp/a\r', b'comp/a\r\nInvalid switch - /a\r\nA>'),
    ]
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for request, want in cases:
                guest.stdin.write(request)
                guest.stdin.flush()
                suffix = next(text for text in (MORE, first, second, b'A>') if want.endswith(text))
                got = receive(guest, suffix)
                if got != want:
                    raise RuntimeError(f'{variant} {request!r} gave {got!r} instead of {want!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    print(f'{variant} comp passed console prompts and redirected end of input')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
        for port in ('native', 'assembly'):
            interactive(Path(work), port)
