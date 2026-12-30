"""check assembly filters against the original dos utilities"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import filters
import reference
from images import ROOT, receive, guest_ram

FILES = {
    **filters.FILES,
    'NULLS': b'B\0\r\nAA\r\nA\0\r\nA\r\n\0\r\n',
}
CASES = list(filters.CASES)
CASES.extend([
    ('sort /+:2<column', 0, b'7\r\n1AA\r\n2ab\r\n3ab\r\n8aB\r\n'),
    ('sort /+2 /r<column', 0, b'8aB\r\n3ab\r\n2ab\r\n1AA\r\n7\r\n'),
    ('sort /+1 /+2<column', 0, b'7\r\n1AA\r\n2ab\r\n3ab\r\n8aB\r\n'),
    ('sort /+65534<column', 0, FILES['COLUMN']),
    ('sort /+2<nulls', 0, b'B\0\r\nA\0\r\nA\r\n\0\r\nAA\r\n'),
    ('sort /r<cp437', 0, b'S\r\n\xe1\r\ne\r\nE\r\n\x82\r\n\x84\r\nA\r\n'),
    ('sort<words.txt', 0, b'\r\na"b\r\nx y\r\nxxy\r\nXY\r\nxy\r\nxy\r\n'),
    ('sort /+<column', 1, b''),
    ('sort /r:x<column', 1, b''),
    ('find /n "a>b"<literal', 0, b'[2]a>b\r\n'),
    ('find /n "a<b"<literal', 0, b'[3]a<b\r\n'),
    ('type words.txt|find "xy"|find /c "xx"', 0, b'1\r\n'),
    ('type line|more|find /n "xy"', 0, b'[3]xy\r\n'),
    ('find /c "x"<nul', 0, b'0\r\n'),
])

# dos cancels the later stages but retains the original output name and mode
LOOPS = [
    ('for %%a in (one two) do echo %%a|find "o">last.out', 'LAST.OUT', b'two\r\n'),
    ('for %%a in (one two) do echo %%a|find "o">>both.out', 'BOTH.OUT', b'one\r\ntwo\r\n'),
    ('for %%a in (one two) do echo %%a|find "x">>miss.out', 'MISS.OUT', b'one\r\ntwo\r\n'),
    ('for %%a in (one two) do echo %%a|find /c "o">>count.out', 'COUNT.OUT', b'one\r\ntwo\r\n'),
    ('for %%a in (one two) do echo %%a|sort|find "x">%%a.out', '%A.OUT', b'two\r\n'),
    ('for %%a in (one two) do echo %%a |find ">">>pad.out', 'PAD.OUT', b'one \r\ntwo \r\n'),
]


def exercise(folder):
    disk = folder / 'commands.img'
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
    for command, name, payload in LOOPS:
        lines.append(command)
        outputs[name] = payload
    lines.append('echo commands complete')
    outputs['LEVELS'] = bytes(status)
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    for name, data in {**FILES, 'AUTOEXEC.BAT': batch}.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    for variant in (('reference', 'assembly') if compare else ('assembly',)):
        actual = reference.boot(folder, disk, variant)
        recorded = actual if compare and variant == 'assembly' else {
            name: data for name, data in actual.items() if name in outputs}
        failures = list(reference.differences(variant, outputs, recorded))
        if failures:
            raise RuntimeError('\n'.join(failures))
        if compare and variant == 'reference':
            outputs = actual
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'assembly matches {source} on {len(CASES)} filter commands and their exit codes '
          f'plus {len(LOOPS)} for loops')


def interactive(volume=None):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram('assembly'),
            '-kernel', ROOT / 'bin/assembly.bin', '-initrd', volume or ROOT / 'bin/disk.img',
            '-display', 'none', '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    cases = [
        (b'for %a in (one two) do echo %a|find "x"\r',
         b'for %a in (one two) do echo %a|find "x"\r\none\r\ntwo\r\n'),
        (b'sort>rows\rz\ra\r\x1a\r', b'sort>rows\r\nz\r\na\r\n^Z\r\n'),
        (b'type rows\r', b'type rows\r\na\r\nz\r\n'),
        (b'sort /r<rows\r', b'sort /r<rows\r\nz\r\na\r\n'),
        (b'sort /+0>rows\r', b'sort /+0>rows\r\nSORT: Parameter value not in allowed range\r\n'),
        (b'sort /x\r', b'sort /x\r\nSORT: Invalid switch\r\n'),
        (b'sort /+bad\r', b'sort /+bad\r\nSORT: Parameter format not correct\r\n'),
        (b'sort /+\r', b'sort /+\r\nSORT: Required parameter missing\r\n'),
        (b'find /n "x"\rabc\rxy\r\x1a\r', b'find /n "x"\r\nabc\r\nxy\r\n[2]xy\r\n^Z\r\n'),
        (b'find /i "x">rows\r', b'find /i "x">rows\r\nFIND: Invalid switch\r\n'),
        (b'more>rows\ra\rb\r\x1a\r', b'more>rows\r\na\r\nb\r\n^Z\r\n'),
        (b'type rows\r', b'type rows\r\n\r\na\r\nb\r\n'),
    ]
    if volume is not None:
        cases.append((b'shortcon\rabcd\r', b'shortcon\r\nabcd\r\nConsole passed\r\n'))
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
    print('assembly filters passed console input and diagnostics')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
    interactive()
