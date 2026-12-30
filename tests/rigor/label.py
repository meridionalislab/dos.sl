"""compare both label commands with dos 4.00 and inspect the resulting volume"""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from asm import make_disk, run
from images import ROOT, receive, guest_ram

PORTS = ('native', 'assembly')
PROMPT = b'Volume label (11 characters, ENTER for none)? '
CONFIRM = b'\r\nDelete current volume label (Y/N)? '
INVALID = b'Invalid characters in volume label\r\n'
FILES = {'BLANK': b'\r\n', 'NEW': b'  from file\r\n', 'RETRY': b'again\r\n', 'SAME': b'keep me'}
CASES = [
    ('<blank', b'', 0),
    ('a:Mixed Case', None, 0),
    ('<new', b'MIXED CASE', 0),
    ('a: ignored<retry', b'FROM FILE', 0),
    ('bad.name<new', b'AGAIN', 0),
    ('a:<retry', b'FROM FILE', 0),
    ('123456789012345', None, 0),
    ('123456789012?<new', b'12345678901', 0),
    ('Z:bad', None, 1),
    ('/a<retry', b'FROM FILE', 0),
    ('My   Disk', None, 0),
    ('+<new', b'MY   DISK', 0),
    ('same', None, 0),
    ('<retry', b'SAME', 0),
    ('éàäáçèê£üîö', None, 0),
    ('<new', b'EA\x8eA\x80EE\x9c\x9aI\x99', 0),
    ('σigma', None, 0),
    ('<new', b'\xe5IGMA', 0),
    ('a:Last label', None, 0),
]


def heading(disk, label):
    with disk.open('rb') as source:
        source.seek(39)
        serial = int.from_bytes(source.read(4), 'little')
    text = b'is ' + label.ljust(11) if label else b'has no label'
    return (b'Volume in drive A ' + text + b'\r\n' +
            f'Volume Serial Number is {serial >> 16:04X}-{serial & 65535:04X}\r\n'.encode() + PROMPT)


def root_slots(data):
    def word(i):
        return int.from_bytes(data[i:i+2], 'little')

    start = word(11) * (word(14) + data[16] * word(22))
    return range(start, start + word(17) * 32, 32)


def inspect(source, disk, name):
    before = source.read_bytes()[:512]
    data = disk.read_bytes()
    if data[:43] != before[:43] or data[54:512] != before[54:]:
        raise RuntimeError(f'{disk} changed serial number or other boot data')
    if data[43:54] != (name or b'NO NAME').ljust(11):
        raise RuntimeError(f'{disk} wrong extended boot label {data[43:54]!r}')
    labels = []
    for p in root_slots(data):
        if not data[p]:
            break
        if data[p] != 229 and data[p+11] & 8:
            labels.append(data[p:p+12] + data[p+26:p+32])
    want = [name.ljust(11) + b'\x28' + bytes(6)] if name else []
    if labels != want:
        raise RuntimeError(f'{disk} invalid label entries {labels!r}')


def prepare(disk):
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    if not compare:
        subprocess.run(['mlabel', '-i', disk, '-c', '::'], check=True)
    return compare


def exercise(folder):
    disk = folder / 'input.img'
    compare = prepare(disk)
    lines = ['@echo off']
    outputs = {}
    levels = bytearray()
    for i, (tail, previous, code) in enumerate(CASES):
        out = f'L{i}.OUT'
        lines.append(f'label {tail}>{out}')
        prompt = heading(disk, previous) if previous is not None else b''
        outputs[out] = prompt + (b'' if code else b'\r\n')
        for level in (1, 2):
            lines.append(f'if errorlevel {level} echo {i}-{level}>>LEVELS')
            if code >= level:
                levels += f'{i}-{level}\r\n'.encode()
    lines += ['label/a<retry>COMPACT', 'path a:\\', 'md SUB', 'cd SUB', 'label a:Last label>SET.OUT',
              'vol>SHOW.OUT', 'cd\\', 'echo commands complete']
    outputs['COMPACT'] = heading(disk, b'LAST LABEL') + b'\r\n'
    outputs['SUB/SET.OUT'] = b'\r\n'
    volume = heading(disk, b'LAST LABEL').removesuffix(PROMPT)
    outputs['SUB/SHOW.OUT'] = b'\r\n ' + volume.replace(b'\r\nVolume', b'\r\n Volume')
    outputs['LEVELS'] = bytes(levels)
    batch = ('\r\n'.join(lines) + '\r\n').encode('cp437')
    for name, data in {**FILES, 'AUTOEXEC.BAT': batch}.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    expected = outputs
    if compare:
        expected = reference.boot(folder, disk, 'reference')
        inspect(disk, folder / 'reference.img', b'LAST LABEL')
        recorded = {name: data for name, data in expected.items() if name in outputs}
        failures = list(reference.differences('reference', outputs, recorded))
        if failures:
            raise RuntimeError('\n'.join(failures))
    for variant in PORTS:
        actual = reference.boot(folder, disk, variant)
        inspect(disk, folder / f'{variant}.img', b'LAST LABEL')
        if not compare:
            actual = {name: data for name, data in actual.items() if name in outputs}
        failures = list(reference.differences(variant, expected, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
    source = 'MS-DOS 4.00' if compare else 'recorded results'
    print(f'both ports match {source} on {len(CASES) + 2} label commands and volume metadata')


def full_root(folder):
    disk = folder / 'input.img'
    compare = prepare(disk)
    batch = (b'@echo off\r\nlabel FULL\r\nif errorlevel 1 echo failed>STATUS\r\n'
             b'echo commands complete\r\n')
    for name, data in [('AUTOEXEC.BAT', batch), ('STATUS', b'')]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    data = disk.read_bytes()
    empty = [p for p in root_slots(data) if data[p] in (0, 229)]
    files = [folder / f'M{i}.TXT' for i in range(len(empty))]
    for file in files:
        file.touch()
    subprocess.run(['mcopy', '-i', disk, *files, '::'], check=True)
    for variant in (('reference', *PORTS) if compare else PORTS):
        results = reference.boot(folder, disk, variant)
        inspect(disk, folder / f'{variant}.img', b'')
        if results.get('STATUS') != b'failed\r\n':
            raise RuntimeError(f'{variant} missed the full root directory')
    print('both ports refused a full root directory')


def plain_boot(folder):
    disk = make_disk(folder, 16, 4096, 1)
    original = bytearray(disk.read_bytes())
    # without the extended signature these bytes belong to the boot program
    original[38:54] = bytes(range(16))
    slot = next(p for p in root_slots(original) if original[p+11] == 8)
    disk.write_bytes(original)
    cases = [(b'label A:New Disk', b'\r\n'), (b'vol', b'\r\n Volume in drive A is NEW DISK   \r\n')]
    for variant in PORTS:
        changed = run(folder, disk, cases, variant)
        if changed[:slot] != original[:slot] or changed[slot+32:] != original[slot+32:]:
            raise RuntimeError(f'{variant} changed bytes outside the volume entry')
        if changed[slot:slot+12] != b'NEW DISK   \x28':
            raise RuntimeError(f'{variant} did not replace the FAT16 label')
    print('both ports preserved the FAT16 boot sector without an extended signature')


def interactive(folder, variant):
    disk = folder / 'console.img'
    shutil.copyfile(ROOT / 'bin/disk.img', disk)
    replies = {'EDIT': b'bad.\r\n  test\r\n', 'KEEP': b'\r\nxN', 'DROP': b'\r\nY'}
    for name, data in replies.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-kernel', ROOT / f'bin/{variant}.bin', '-append', 'dos-pio',
            '-drive', f'if=ide,index=0,format=raw,file={disk}', '-display', 'none',
            '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    old = heading(disk, b'MSDOS')
    new = heading(disk, b'TEST')
    cases = [
        (b'label\r\rxn', b'label\r\n' + old + b'\r\n' + CONFIRM * 2 + b'\r\n'),
        (b'label\rbad*\rtest\r', b'label\r\n' + old + b'bad*\r\n' + INVALID + PROMPT + b'test\r\n\r\n'),
        (b'label\r\ry', b'label\r\n' + new + b'\r\n' + CONFIRM + b'\r\n'),
        (b'label\r\r', b'label\r\n' + heading(disk, b'') + b'\r\n\r\n'),
        (b'label <edit\r', b'label <edit\r\n' + heading(disk, b'') + INVALID + PROMPT + b'\r\n'),
        (b'label <keep\r', b'label <keep\r\n' + new + CONFIRM * 2 + b'\r\n'),
        (b'label\rstop\x03', b'label\r\n' + new + b'stop\r\n\r\n'),
        (b'if errorlevel 1 echo abort\r', b'if errorlevel 1 echo abort\r\nabort\r\n'),
        (b'label\r\r\x03', b'label\r\n' + new + b'\r\n' + CONFIRM + b'\r\n'),
        (b'label <drop\r', b'label <drop\r\n' + new + CONFIRM + b'\r\n'),
        (b'label <nul\r', b'label <nul\r\n' + heading(disk, b'') + b'\r\n'),
        (b'if errorlevel 1 echo eof\r', b'if errorlevel 1 echo eof\r\neof\r\n'),
        (b'label z:x\r', b'label z:x\r\nInvalid drive specification\r\n'),
    ]
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            for request, want in cases:
                guest.stdin.write(request)
                guest.stdin.flush()
                actual = receive(guest, b'\r\nA>')
                if actual != want + b'A>':
                    raise RuntimeError(f'{variant} {request!r} gave {actual!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    inspect(ROOT / 'bin/disk.img', disk, b'')
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    print(f'{variant} label passed console editing and deletion')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
        plain_boot(Path(work))
        for variant in PORTS:
            interactive(Path(work), variant)
    with tempfile.TemporaryDirectory() as work:
        full_root(Path(work))
