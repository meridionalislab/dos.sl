"""check national language services against dos 4.00 and exercise chcp"""

from hashlib import sha256
from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT, receive, client_bytes, guest_ram

# the guest removes the two load dependent pointers after calling the mapper
REPORT = '357fab4bfbdde936705b78d955c1b4995b7d2955fd17e63b95731a1119e9522f'
ACTIVE = b'Active code page: 437\r\n'
MISSING = b'NLSFUNC not installed\r\n'
RANGE = b'Parameter value not in allowed range -  '
ATTACHED = b'Parameter format not correct - '
FORMAT = ATTACHED + b' '
CASES = [
    ('chcp', ACTIVE),
    ('chcp 437', MISSING),
    ('chcp 850', MISSING),
    ('chcp 99', RANGE + b'99\r\n'),
    ('chcp 100', MISSING),
    ('chcp 999', MISSING),
    ('chcp 1000', RANGE + b'1000\r\n'),
    ('chcp 0437', MISSING),
    ('chcp 4294967295', RANGE + b'4294967295\r\n'),
    ('chcp 4294967296', FORMAT + b'4294967296\r\n'),
    ('chcp +437', FORMAT + b'+437\r\n'),
    ('chcp 437x', FORMAT + b'437x\r\n'),
    ('chcp =bad', b'Invalid keyword -  =bad\r\n'),
    ('chcp 437 850', b'Too many parameters - 850\r\n'),
    ('chcp 437,850', b'Too many parameters - 850\r\n'),
    ('chcp /?', b'Invalid switch -  /?\r\n'),
    ('chcp/?', b'Invalid switch - /?\r\n'),
    ('chcp    99', RANGE + b'   99\r\n'),
    ('chcp=850', b'Invalid keyword - =850\r\n'),
    (r'chcp\x', b'Parameter format not correct - \\x\r\n'),
    ('chcp 437 x=1', b'Invalid keyword - x=1\r\n'),
    ('chcp 437/abc', b'Invalid switch - /abc\r\n'),
    ('chcp', ACTIVE),
]
SEPARATORS = [
    ('chcp;437', ATTACHED + b';437\r\n'),
    ('chcp+437', ATTACHED + b'+437\r\n'),
    ('chcp.437', ATTACHED + b'.437\r\n'),
    ('chcp:437', ATTACHED + b':437\r\n'),
    ('chcp[437', ATTACHED + b'[437\r\n'),
    ('chcp]437', ATTACHED + b']437\r\n'),
    ('chcp"437"', ATTACHED + b'"437"\r\n'),
    ('chcp 437;850', FORMAT + b'437;850\r\n'),
    ('chcp 437/1', FORMAT + b'437/1\r\n'),
    ('chcp,437', b'Too many parameters - 437\r\n'),
    ('chcp,', MISSING),
    ('chcp 437,', MISSING),
    ('chcp 437 ,', MISSING),
    ('chcp 437,,', b'Too many parameters - ,\r\n'),
    ('chcp , ,437', b'Too many parameters -  ,\r\n'),
    ('chcp 437, 850', b'Too many parameters -  850\r\n'),
    ('chcp 437 850 ,999', b'Too many parameters - 850 ,\r\n'),
    ('chcp 99 ,850', RANGE + b'99 ,\r\n'),
    ('chcp 437, /x,', b'Invalid switch -  /x\r\n'),
    ('chcp /x=y,', b'Invalid switch -  /x=y,\r\n'),
    ('chcp 437= , ,x', b'Invalid keyword -  437= , ,\r\n'),
    ('chcp ,=x,y', b'Invalid keyword - =x,\r\n'),
    ('chcp', ACTIVE),
]
PORTS = ('native', 'assembly')


def exercise(folder, cases):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off', 'nls>RESULT.BIN']
    outputs = {}
    levels = bytearray()
    for i, (command, message) in enumerate(cases):
        name = f'C{i}.OUT'
        lines += [f'{command}>{name}', f'if errorlevel 8 echo failed>>LEVELS',
                  f'if errorlevel 7 echo {i}>>LEVELS']
        outputs[name] = message if message == ACTIVE else b''
        levels += f'{i}\r\n'.encode()
    lines.append('echo commands complete')
    outputs['LEVELS'] = bytes(levels)
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    for name, data in [('NLS.COM', client_bytes('nls')), ('AUTOEXEC.BAT', batch)]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    expected = None
    for variant in (('reference', *PORTS) if compare else PORTS):
        actual = reference.boot(folder, disk, variant)
        report = actual.get('RESULT.BIN', b'')
        if len(report) != 630 or sha256(report).hexdigest() != REPORT:
            raise RuntimeError(f'{variant} unexpected country records and tables {report!r}')
        results = {name: data for name, data in actual.items() if name in outputs}
        failures = list(reference.differences(variant, outputs, results))
        if expected is not None:
            failures.extend(reference.differences(variant, expected, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
        if expected is None:
            expected = actual
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
        messages = [message.rstrip() for _, message in cases if message != ACTIVE]
        if [row for row in rows if row][-len(messages)-2:-2] != messages:
            raise RuntimeError(f'{variant} unexpected chcp diagnostics {rows!r}')
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'both ports match {source} on country services and {len(cases)} chcp commands')


def interactive(variant):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-initrd', ROOT / 'bin/disk.img',
            '-display', 'none', '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for command, message in CASES + SEPARATORS:
                guest.stdin.write(command.encode() + b'\r')
                guest.stdin.flush()
                result = receive(guest, b'\r\nA>')
                if result != command.encode() + b'\r\n' + message + b'A>':
                    raise RuntimeError(f'{variant} {command} returned {result!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    print(f'{variant} chcp passed console diagnostics')


if __name__ == '__main__':
    # each batch must fit on the final screen with the completion line and prompt
    for group in (CASES, SEPARATORS):
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='nls-') as name:
            exercise(Path(name), group)
    for port in PORTS:
        interactive(port)
