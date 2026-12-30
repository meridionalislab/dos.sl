"""check both exe2bin ports against the dos 4.00 converter"""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT, receive, guest_ram

PORTS = ('native', 'assembly')


def mz(data, paragraphs=32, ip=0, cs=0, ss=0, sp=0, fixes=()):
    size = 16 * paragraphs + len(data)
    header = struct.pack('<14H', 0x5a4d, size % 512, (size + 511) // 512, len(fixes),
                         paragraphs, 0, 65535, ss, sp, 0, ip, cs, 28, 0)
    pairs = b''.join(struct.pack('<HH', *pair) for pair in fixes)
    return (header + pairs).ljust(16 * paragraphs, b'H') + data


def relocated(base):
    return struct.pack('<H14xH', (base + 1) % 65536, (base - 1) % 65536)


BAD = b'File cannot be converted\r\n'
BIG = b'Insufficient memory\r\n'
PROMPT = b'Fix-ups needed - base segment (hex):'
BODY = b'bin\x00\x1a\xff'
PAGE = bytes(range(256)) * 2
FILES = {
    'ONE.EXE': mz(BODY) + b'overlay',
    'DIR/SUB.EXE': mz(b'sub'),
    'DIR/DRIVE.EXE': mz(b'drive'),
    'SAMPLE.DAT': mz(b'data'),
    'NOEXT': mz(b'no extension'),
    'ROUND.EXE': mz(b'x' * 464 + b'rounded', paragraphs=3),
    'WIDE.EXE': mz(PAGE, paragraphs=64),
    'LAST.EXE': mz(PAGE * 127),
    'LARGE.EXE': mz(PAGE * 127 + b'x'),
    'HUGE.EXE': mz(b'x', paragraphs=4065),
    'ZERO.EXE': mz(b''),
    'COM.EXE': mz(bytes(256) + b'com', ip=256),
    'FIX.EXE': mz(relocated(0), fixes=((0, 0), (0, 1))),
    'REPEAT.EXE': mz(b'\xff\xff', fixes=((0, 0), (0, 0))),
    'IP.EXE': mz(b'code', ip=1),
    'CS.EXE': mz(b'code', cs=1),
    'SS.EXE': mz(b'code', ss=1),
    'SP.EXE': mz(b'code', sp=1),
    'CFIX.EXE': mz(bytes(260), ip=256, fixes=((0, 0),)),
    'BAD.EXE': b'ZM' + mz(b'bad')[2:],
    'EMPTY.EXE': b'',
    'OLD.BIN': b'must be truncated',
    'RO.BIN': b'must be preserved',
    'KEEP.BIN': b'preserve after error',
    'HEX': b'1aF0\r\n',
    'RETRY': b'\r\n12z\r\n3\r\n',
    'OVER': b'ffffa\r\n',
    'LEVELS': b'',
}
CASES = [
    ('one', b''),
    ('one.exe old', b''),
    ('one noext2.', b''),
    ('one dir', b''),
    (r'dir\sub', b''),
    ('dir\\sub dir\\', b''),
    (r'a:one a:\dir\new', b''),
    (r'dir\drive a:', b''),
    ('one,comma', b''),
    ('one;semi', b''),
    ('one+plus', b''),
    ('sample.dat', b''),
    ('noext.', b''),
    ('round', b''),
    ('wide', b''),
    ('last', b''),
    ('large', BIG),
    ('huge', BIG),
    ('zero', b''),
    ('com run.com', b''),
    ('fix<hex', PROMPT + b'1aF0\r'),
    ('fix again<retry', PROMPT + b'\r' + PROMPT + b'12z\r' + PROMPT + b'3\r'),
    ('repeat<over', PROMPT + b'ffff\x07\r'),
    ('ip', BAD), ('cs', BAD), ('ss', BAD), ('sp', BAD),
    ('cfix', BAD), ('bad keep.bin', BAD), ('empty', BAD),
    ('one ro.bin', b''),
    ('absent', b''),
    (r'missing\one', b''),
    ('one z:out', b''),
    ('one *.bin', b''),
    ('one ?a.bin', b''),
    ('one extra more', b''),
    ('/a', b''),
    ('one /x', b''),
    ('x=y', b''),
    ('one x=3', b''),
    ('"one"', b''),
    ('', b''),
]
OUTPUTS = {
    'ONE.BIN': BODY, 'OLD.BIN': BODY, 'NOEXT2': BODY, 'DIR/ONE.BIN': BODY,
    'SUB.BIN': b'sub', 'DIR/SUB.BIN': b'sub', 'DIR/NEW.BIN': BODY, 'DRIVE.BIN': b'drive',
    'COMMA.BIN': BODY, 'SEMI.BIN': BODY, 'PLUS.BIN': BODY,
    'SAMPLE.BIN': b'data', 'NOEXT.BIN': b'no extension', 'ROUND.BIN': b'rounded',
    'WIDE.BIN': PAGE, 'LAST.BIN': PAGE * 127, 'ZERO.BIN': b'', 'RUN.COM': b'com',
    'FIX.BIN': relocated(0x1af0), 'AGAIN.BIN': relocated(0x123), 'REPEAT.BIN': b'\xfd\xff',
}
ERRORS = [
    b'Access denied  - RO.BIN',
    b'File not found - ABSENT.EXE',
    b'Path not found - MISSING\\ONE.EXE',
    b'Path not found - Z:OUT.BIN',
    b'Invalid data - *.BIN',
    b'Invalid data - ?A.BIN',
    b'Too many parameters - more',
    b'Invalid switch -  /a',
    b'Invalid switch - /x',
    b'Invalid keyword -  x=y',
    b'Invalid keyword - x=3',
    b'Parameter format not correct -  "one"',
    b'Required parameter missing -',
]
# keep the original command tail including any blanks before the first argument
REFUSED = [
    ('/a', b'Invalid switch - /a'),
    ('   /a', b'Invalid switch -    /a'),
    ('\t/a', b'Invalid switch -        /a'),
    ('=one', b'Invalid keyword - =one'),
    (',one keep.bin', b'Required parameter missing - ,'),
    (';one keep.bin', b'Required parameter missing - ;'),
    (' ,one keep.bin', b'Required parameter missing -  ,'),
    (' ;one keep.bin', b'Required parameter missing -  ;'),
    (' +one keep.bin', b'Parameter format not correct -  +one'),
    (' one,,keep.bin', b'Too many parameters - keep.bin'),
    (' one;;keep.bin', b'Too many parameters - keep.bin'),
    (' one++keep.bin', b'Parameter format not correct - +keep.bin'),
    (' one + keep.bin', b'Parameter format not correct - +'),
    (' one +keep.bin', b'Parameter format not correct - +keep.bin'),
    (' one, ,keep.bin', b'Too many parameters - keep.bin'),
    (' one,;keep.bin', b'Too many parameters - keep.bin'),
]


def run_batch(folder, disk, variants, cases, files, errors):
    lines = ['@echo off']
    outputs = {**FILES, **files}
    for i, (tail, message) in enumerate(cases):
        lines += [f'exe2bin{tail}>R{i}.OUT', f'if errorlevel 1 echo {i}>>LEVELS']
        outputs[f'R{i}.OUT'] = message
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'], input=batch, check=True)
    for variant in variants:
        actual = reference.boot(folder, disk, variant)
        found = {name: data for name, data in actual.items()
                 if name in outputs or name.endswith('.BIN')}
        failures = list(reference.differences(variant, outputs, found))
        if failures:
            raise RuntimeError('\n'.join(failures))
        screen = (folder / 'screen').read_bytes()[::2]
        rows = [screen[i:i+80].rstrip() for i in range(0, 2000, 80)]
        messages = [row for row in rows if row][-len(errors)-2:-2]
        if messages != errors:
            raise RuntimeError(f'{variant} unexpected diagnostics {messages!r}')


def exercise(folder):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    subprocess.run(['mmd', '-i', disk, '::DIR'], check=True)
    for name, data in FILES.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    subprocess.run(['mattrib', '-i', disk, '+r', '::RO.BIN'], check=True)
    variants = ('reference', *PORTS) if compare else PORTS
    run_batch(folder, disk, variants, [(' ' + args, output) for args, output in CASES], OUTPUTS, ERRORS)
    # use a second boot so every diagnostic fits on the vga screen
    refused = folder / 'refused'
    refused.mkdir()
    run_batch(refused, disk, variants, [(tail, b'') for tail, _ in REFUSED], {},
              [error for _, error in REFUSED])
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'both ports match {source} on {len(CASES) + len(REFUSED)} exe2bin commands and exit codes')


def tabs(folder):
    folder = folder / 'tabs'
    folder.mkdir()
    disk = folder / 'tabs.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    lines = [
        '@echo off',
        'if exist\tone.exe exe2bin one a',
        'if errorlevel 0\texe2bin one b',
        'for %%i\tin (c) do exe2bin one %%i',
        'for %%i in\t(d) do exe2bin one %%i',
        'for %%i in (e) do\texe2bin one %%i',
        'for\t%%i in (f) do exe2bin one %%i',
        'call dojob one\talpha',
        'find "abc"\tfoo>result.txt',
        'echo commands complete',
    ]
    files = {'ONE.EXE': FILES['ONE.EXE'], 'DOJOB.BAT': b'@exe2bin %1 %2\r\n',
             'FOO': b'abc\r\n', 'CONFIG.SYS': b'BUFFERS=80\r\n',
             'AUTOEXEC.BAT': ('\r\n'.join(lines) + '\r\n').encode()}
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    for port in (('reference', *PORTS) if compare else PORTS):
        actual = reference.boot(folder, disk, port)
        if actual.get('ALPHA.BIN') != BODY or 'ONE.BIN' in actual:
            raise RuntimeError(f'{port} dropped a batch argument after a tab')
        if actual.get('RESULT.TXT') != b'\r\n---------- FOO\r\nabc\r\n':
            raise RuntimeError(f'{port} failed to find a file after a tab')
        for letter in 'ABCDEF':
            if actual.get(letter + '.BIN') != BODY:
                raise RuntimeError(f'{port} failed to convert {letter} after a tab separator')
    print('both ports passed eight tab cases in conditional commands loops batch calls and find')


def interactive(folder, variant):
    disk = folder / 'console.img'
    shutil.copyfile(ROOT / 'bin/disk.img', disk)
    # check short reads and bounds without relying on uninitialized dos memory
    crossing = bytearray(mz(b'word', fixes=((0, 0),)))
    struct.pack_into('<H', crossing, 24, 511)
    files = {'FIX.EXE': FILES['FIX.EXE'], 'LARGE.EXE': mz(PAGE), 'NOBASE': b'',
             'SHORT.EXE': mz(b'short' + bytes(32))[:-32],
             'PART.EXE': mz(b'word', fixes=((3, 0),)),
             'FAR.EXE': mz(b'word', fixes=((0, 0x1000),)),
             'CROSS.EXE': crossing, 'TABLE.EXE': FILES['FIX.EXE'][:31]}
    for name, data in files.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-initrd', disk, '-display', 'none',
            '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    cases = [
        (b'exe2bin/a\r', b'exe2bin/a\r\nInvalid switch - /a\r\nA>'),
        (b'exe2bin fix\r', b'exe2bin fix\r\n' + PROMPT),
        (b'G\r', b'G\r' + PROMPT),
        (b'A\r', b'A\rA>'),
        (b'type fix.bin\r', b'type fix.bin\r\n' + relocated(10) + b'A>'),
        (b'exe2bin large\r', b'exe2bin large\r\nA>'),
        (b'exe2bin short\r', b'exe2bin short\r\nA>'),
        (b'type short.bin\r', b'type short.bin\r\nshort' + bytes(32) + b'A>'),
        (b'exe2bin fix unused<nobase\r', b'exe2bin fix unused<nobase\r\n' + PROMPT + BAD + b'A>'),
        (b'exe2bin part\r', b'exe2bin part\r\n' + PROMPT),
        (b'0\r', b'0\r' + BAD + b'A>'),
        (b'type part.bin\r', b'type part.bin\r\nFile not found - PART.BIN\r\nA>'),
        (b'exe2bin table\r', b'exe2bin table\r\n' + BAD + b'A>'),
        (b'exe2bin cross\r', b'exe2bin cross\r\n' + BAD + b'A>'),
        (b'exe2bin far fix.bin\r', b'exe2bin far fix.bin\r\n' + PROMPT),
        (b'1\r', b'1\r' + BAD + b'A>'),
        (b'type fix.bin\r', b'type fix.bin\r\n' + relocated(10) + b'A>'),
        (b'exe2bin fix\r', b'exe2bin fix\r\n' + PROMPT),
        (b'1\x08f\x1b5\r', b'1\x08 \x08f\\\r\n5\rA>'),
        (b'type fix.bin\r', b'type fix.bin\r\n' + relocated(5) + b'A>'),
        (b'exe2bin fix\r', b'exe2bin fix\r\n' + PROMPT),
        (b'\x03', BAD + b'A>'),
    ]
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for request, want in cases:
                guest.stdin.write(request)
                guest.stdin.flush()
                got = receive(guest, PROMPT if want.endswith(PROMPT) else b'A>')
                if got != want:
                    raise RuntimeError(f'{variant} {request!r} gave {got!r} instead of {want!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    print(f'{variant} exe2bin passed console input and bounds checks')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
        tabs(Path(work))
        for port in PORTS:
            interactive(Path(work), port)
