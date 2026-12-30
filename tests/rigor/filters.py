"""check native find sort and more against redirected output from dos 4.00"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT, receive, client_bytes, guest_ram

FILES = {
    # load the packed find executable above the first 64 kib on dos
    'CONFIG.SYS': b'BUFFERS=80\r\n',
    'WORDS.TXT': b'xxy\r\nXY\r\nxy\r\na"b\r\nx y\r\n\r\nxy\r\n\x1axy\r\n',
    'COLUMN': b'2ab\r\n1AA\r\n3ab\r\n7\r\n8aB\r\n',
    'CP437': b'\x82\r\nA\r\nE\r\ne\r\n\x84\r\n\xe1\r\nS\r\n',
    'MANY': b'x\r\n' * 300,
    'LINE': b'x\r\nxy\r\n',
    'TABS': b'a\tb\tc\r\nx\tv\tZ\r\n',
    'SPLIT': b'\r' * 4095 + b'X\r\nY\x1aZ',
    'LONG': b'x' * 4091 + b'\r\nabcxy\r\nbar\r\n',
    'FULL': b'a' * 4096 + b'\r\nb\r\n',
    'MAXIMUM': b'x' * 65275 + b'\r\n',
    'ROLL': b'x\n' * 65536,
    'OVERFLOW': b'f' * 65278,
    'EMPTY': b'',
    'LF': b'x\nxx\nxy',
    'SHORT': b'a\r\nb\x1a',
    'SPACES': b'\r\n \r\n  \r\n!\r\n\t\r\n',
    'WRAP': b'a\r\nxy\r\ny\r\n',
    'LITERAL': b'a|b\r\na>b\r\na<b\r\n',
}

CASES = [
    ('more<empty', 0, b'\r\n'),
    ('more<tabs', 0, b'\r\na       b       c\r\nx       v       Z\r\n'),
    ('more<split', 0, b'\r\n' + b'\r' * 4095 + b'X\r\nY'),
    ('more /a <words.txt', 0, b'\r\n' + FILES['WORDS.TXT'].split(b'\x1a')[0]),
    ('type words.txt|more', 0, b'\r\n' + FILES['WORDS.TXT'].split(b'\x1a')[0]),
    ('sort<empty', 0, b'\r\n'),
    ('sort<short', 0, b'a\r\nb\r\n'),
    ('sort /r<column', 0, b'8aB\r\n7\r\n3ab\r\n2ab\r\n1AA\r\n'),
    ('sort /+2<column', 0, b'7\r\n1AA\r\n2ab\r\n3ab\r\n8aB\r\n'),
    ('sort /r/+2<column', 0, b'8aB\r\n3ab\r\n2ab\r\n1AA\r\n7\r\n'),
    ('sort/r/+2<column', 0, b'8aB\r\n3ab\r\n2ab\r\n1AA\r\n7\r\n'),
    ('sort /+65535<wrap', 0, b'a\r\ny\r\nxy\r\n'),
    ('sort<cp437', 0, b'A\r\n\x84\r\n\x82\r\nE\r\ne\r\n\xe1\r\nS\r\n'),
    ('sort<spaces', 0, b'\t\r\n \r\n  \r\n\r\n!\r\n'),
    ('sort /+0<column', 1, b''),
    ('sort /+65536<column', 1, b''),
    ('sort /+bad<column', 1, b''),
    ('sort /X<column', 1, b''),
    ('sort a.txt', 1, b''),
    ('sort<maximum', 0, FILES['MAXIMUM']),
    ('sort<overflow', 1, b''),
    ('find "xy" words.txt', 0, b'\r\n---------- WORDS.TXT\r\nxxy\r\nxy\r\nxy\r\n'),
    ('find /n "xy" words.txt,line', 0,
     b'\r\n---------- WORDS.TXT\r\n[1]xxy\r\n[3]xy\r\n[7]xy\r\n\r\n---------- LINE\r\n[2]xy\r\n'),
    ('find /v/n "xy"<words.txt', 0, b'[2]XY\r\n[4]a"b\r\n[5]x y\r\n[6]\r\n'),
    ('find "xy" words.txt /c /n line', 0, b'\r\n---------- WORDS.TXT: 3\r\n\r\n---------- LINE: 1\r\n'),
    ('find/c/n "xy" line', 0, b'\r\n---------- LINE: 1\r\n'),
    ('find /N "xy" <lf', 0, b'[3]xy\r\n'),
    ('find /c "xy"<empty', 0, b'0\r\n'),
    ('find "absent"<words.txt', 0, b''),
    ('find /c "x"<roll', 0, b'0\r\n'),
    ('find /v ""<lf', 0, b'x\nxx\nxy\r\n'),
    ('find "a""b"<words.txt', 0, b'a"b\r\n'),
    ('find "x y"<words.txt', 0, b'x y\r\n'),
    ('find /n "xy"<long', 0, b'[2]abcxy\r\n'),
    ('find /c /v ""<full', 0, b'3\r\n'),
    ('find /c "x" many line', 0, b'\r\n---------- MANY: 300\r\n\r\n---------- LINE: 258\r\n'),
    ('find "xy" absent line', 0, b'\r\n---------- LINE\r\nxy\r\n'),
    ('find "XY" *.txt', 0, b''),
    ('find xy words.txt', 2, b''),
    ('find /I "xy"<words.txt', 2, b''),
    ('find', 2, b''),
    ('find /c "a|b"<literal', 0, b'1\r\n'),
    ('find /n "xy" words.txt|sort /R', 0,
     b'[7]xy\r\n[3]xy\r\n[1]xxy\r\n---------- WORDS.TXT\r\n\r\n'),
    ('sort <column | find /C "ab"', 0, b'2\r\n'),
]


def exercise(folder):
    disk = folder / 'filters.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off']
    outputs = {}
    status = bytearray()
    for i, (command, code, payload) in enumerate(CASES):
        name = f'R{i}.OUT'
        lines.append(f'{command}>{name}')
        outputs[name] = payload
        for level in range(1, 4):
            lines.append(f'if errorlevel {level} echo {i}-{level}>>LEVELS')
            if code >= level:
                status += f'{i}-{level}\r\n'.encode()
    lines.append('echo commands complete')
    outputs['LEVELS'] = bytes(status)
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    for name, data in {**FILES, 'AUTOEXEC.BAT': batch}.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    if compare:
        expected = reference.boot(folder, disk, 'reference')
        recorded = {name: data for name, data in expected.items() if name in outputs}
        failures = list(reference.differences('reference', outputs, recorded))
        if failures:
            raise RuntimeError('\n'.join(failures))
    else:
        expected = outputs
    actual = reference.boot(folder, disk, 'native')
    if not compare:
        actual = {name: data for name, data in actual.items() if name in outputs}
    failures = list(reference.differences('native', expected, actual))
    if failures:
        raise RuntimeError('\n'.join(failures))
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'native matches {source} on {len(CASES)} find sort and more commands and their exit codes')


def interactive(disk):
    shutil.copyfile(ROOT / 'bin/disk.img', disk)
    subprocess.run(['mcopy', '-i', disk, '-', '::SHORTCON.COM'], input=client_bytes('shortcon'), check=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram('native'),
            '-kernel', ROOT / 'bin/native.bin', '-initrd', disk,
            '-display', 'none', '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    cases = [
        (b'shortcon\rabcd\r', b'shortcon\r\nabcd\r\nConsole passed\r\n'),
        (b'more>rows\ra\rb\r\x1a\r', b'more>rows\r\na\r\nb\r\n^Z\r\n'),
        (b'type rows\r', b'type rows\r\n\r\na\r\nb\r\n'),
        (b'find /n "x"\rabc\rxy\r\x1a\r', b'find /n "x"\r\nabc\r\nxy\r\n[2]xy\r\n^Z\r\n'),
        (b'sort>rows\rz\ra\r\x1a\r', b'sort>rows\r\nz\r\na\r\n^Z\r\n'),
        (b'type rows\r', b'type rows\r\na\r\nz\r\n'),
        (b'find /i "x">rows\r', b'find /i "x">rows\r\nFIND: Invalid switch\r\n'),
        (b'sort /+0\r', b'sort /+0\r\nSORT: Parameter value not in allowed range\r\n'),
    ]
    cases.extend([(b'echo row>>page.txt\r', b'echo row>>page.txt\r\n')] * 24)
    cases.extend([(b'more<page.txt>page.out\r ', b'more<page.txt>page.out\r\n-- More --\r\n\r\n'),
                  (b'find /c "row"<page.out\r', b'find /c "row"<page.out\r\n24\r\n')])
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for request, expected in cases:
                guest.stdin.write(request)
                guest.stdin.flush()
                actual = receive(guest, b'\r\nA>')
                if actual != expected + b'A>':
                    raise RuntimeError(f'console request {request!r} returned {actual!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    print('native filters passed console input and diagnostics')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
        interactive(Path(work) / 'console.img')
