"""test sys on disposable volumes. boot the transferred system as a real floppy."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference

HOME = reference.REFERENCE.parent
ORIGINAL = all((HOME / name).is_file()
               for name in ('boot.bin', 'reference.img', 'COMMAND.COM', 'IO.SYS', 'MSDOS.SYS', 'SYS.COM'))
KEEP = bytes(range(256)) * 11
REQUIRED = 'Required parameter missing'
FORMAT = 'Parameter format not correct - '
EXTRA = 'Too many parameters - '
INVALID = 'Invalid drive specification'
ALIAS = 'Cannot SYS a SUBSTed or ASSIGNed drive'
SYNTAX = [
    ('sys', REQUIRED), ('sys /?', FORMAT + ' /?'), ('sys /x:1', FORMAT + ' /x:1'),
    ('sys a:', 'Cannot specify default drive'), ('sys abc', REQUIRED), ('sys z:', INVALID),
    ('sys a: a: a:', EXTRA + 'a:'), ('sys . a:', 'Extended Error 238'),
    ('sys z: a:', INVALID), ('sys a: z:', INVALID), ('sys a: /s', FORMAT + '/s'),
    ('sys a: a', FORMAT + 'a'), ('sys a: z: test', EXTRA + 'test'),
    ('sys a: a: /?', FORMAT + '/?'), ('sys a:=', FORMAT + ' a:='),
    ('sys "a:"', FORMAT + ' "a:"'), ('sys *.*', REQUIRED), ('sys aa:', REQUIRED),
    ('subst d: a:\\', ''), ('sys d:', ALIAS), ('sys a: d:', ALIAS),
    ('assign b=a', ''), ('sys b:', ALIAS), ('sys a: b:', ALIAS),
]


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def screen(folder):
    data = (folder / 'screen').read_bytes()[::2]
    return [row for i in range(0, 2000, 80) if (row := data[i:i+80].rstrip())]


def syntax(folder, cases):
    folder.mkdir()
    disk = folder / 'source.img'
    lines = ['@echo off', 'echo syntax']
    expected = [b'syntax']
    for i, (command, message) in enumerate(cases):
        lines.append(f'{command}>g{i}.out')
        if command.startswith('sys'):
            lines.append(f'if errorlevel 1 echo failed {i}')
        if message:
            expected.append(message.encode())
    lines.append('echo commands complete')
    for port in (('reference', *reference.PORTS) if ORIGINAL else reference.PORTS):
        shutil.copyfile(reference.REFERENCE if port == 'reference' else reference.ROOT / 'bin/disk.img', disk)
        put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
        tree = reference.boot(folder, disk, port)
        if screen(folder)[-len(expected)-2:-2] != expected:
            raise RuntimeError(f'{port} unexpected SYS messages {screen(folder)!r}')
        if any(tree.get(f'G{i}.OUT') != b'' for i in range(len(cases))):
            raise RuntimeError(f'{port} SYS sent diagnostics to redirected output')


def prepare(folder, bits, size, sectors):
    folder.mkdir()
    disk = folder / 'source.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                    disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    # force sys to relocate both directory entries and live boot clusters.
    put(disk, 'FIRST', KEEP)
    put(disk, 'COMMAND.COM', (HOME / 'COMMAND.COM').read_bytes())
    subprocess.run(['mmd', '-i', disk, '::SRC'], check=True)
    for name in ('IO.SYS', 'MSDOS.SYS'):
        put(disk, 'SRC/' + name, (HOME / name).read_bytes())
    put(disk, 'AUTOEXEC.BAT', b'@echo off\r\nsys a:\\src a:\r\nif errorlevel 1 echo failed\r\necho commands complete\r\n')
    return disk


def check_system(folder, port, disk):
    tree = reference.boot(folder, disk, port)
    drive = folder / f'{port}.img'
    if screen(folder)[-3] != b'System transferred':
        raise RuntimeError(f'{port} SYS transfer failed {screen(folder)!r}')
    verify_transfer(port, disk, drive, tree, subdirectory=True)
    return drive, tree


def verify_transfer(port, disk, drive, tree, subdirectory=False):
    before, image = disk.read_bytes(), drive.read_bytes()
    template = bytearray((HOME / 'boot.bin').read_bytes())
    template[11:62] = before[11:62]
    template[36] = 128 if before[21] == 248 else 0
    if image[:512] != template:
        raise RuntimeError(f'{port} SYS boot code or parameter block changed')
    fat = int.from_bytes(image[14:16], 'little') * 512
    stride = int.from_bytes(image[22:24], 'little') * 512
    root = fat + stride * image[16]
    data = root + ((int.from_bytes(image[17:19], 'little') + 15) // 16) * 512
    if (image[fat:fat+stride] != image[fat+stride:root]
            or image[root:root+12] != b'IO      SYS\x07'
            or image[root+32:root+44] != b'MSDOS   SYS\x07'
            or image[root+26:root+28] != b'\x02\0'
            or image[data:data+1536] != (HOME / 'IO.SYS').read_bytes()[:1536]):
        raise RuntimeError(f'{port} SYS failed boot area or FAT mirror checks')
    for name in ('IO.SYS', 'MSDOS.SYS', 'COMMAND.COM'):
        expected = (HOME / name).read_bytes()
        if tree[name] != expected or (subdirectory and name != 'COMMAND.COM' and tree['SRC/' + name] != expected):
            raise RuntimeError(f'{port} SYS damaged {name}')
    if 'FIRST' in tree and tree['FIRST'] != KEEP:
        raise RuntimeError(f'{port} SYS damaged a displaced file')


def transfer(folder, layout):
    disk = prepare(folder, *layout)
    for port in reference.PORTS:
        drive, tree = check_system(folder, port, disk)
        if tree.get('FIRST') != KEEP:
            raise RuntimeError(f'{port} SYS lost the first file')
        if layout[1] == 1440:
            boot_transfer(folder, port, drive)


def boot_transfer(folder, port, drive):
    # boot directly via the pc bios, without either slang kernel.
    put(drive, 'AUTOEXEC.BAT', b'@echo off\r\nver>version\r\necho commands complete\r\n')
    work = folder / ('boot-' + port)
    work.mkdir()
    booted = reference.boot(work, drive, 'reference')
    if booted.get('VERSION') != b'\r\nMS-DOS Version 4.00\r\n':
        raise RuntimeError(f'{port} SYS transfer failed to boot original COMMAND.COM')


def pair(folder, layout, command, full=False):
    """boot a with a private second drive and check both images after sys."""
    folder.mkdir()
    a, b = folder / 'source.img', folder / 'second.img'
    bits, size, sectors = layout
    reverse = command == 'sys b: a:'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                    b, str(size)], check=True, stdout=subprocess.DEVNULL)
    put(b, 'FIRST', KEEP)
    put(b, 'COMMAND.COM', (HOME / 'COMMAND.COM').read_bytes())
    if reverse:
        for name in ('IO.SYS', 'MSDOS.SYS'):
            put(b, name, (HOME / name).read_bytes())
    if full:
        count = int.from_bytes(b.read_bytes()[17:19], 'little')
        for i in range(count - 3):
            put(b, f'F{i}', b'')
    shutil.copyfile(reference.REFERENCE, a)
    put(a, 'AUTOEXEC.BAT', (f'@echo off\r\necho transferring\r\n{command}\r\n'
                            'if errorlevel 1 echo failed\r\necho commands complete\r\n').encode())
    guests = ('reference', *reference.PORTS) if size == 1440 and not full else reference.PORTS
    for port in guests:
        if port == 'native':
            subprocess.run(['mdel', '-i', a, '::SYS.COM'], check=True)
        reference.boot(folder, a, port, secondary=b)
        first, second = folder / f'{port}.img', folder / f'{port}-b.img'
        status = b'No room for system on destination disk' if full else b'System transferred'
        if screen(folder)[-4:] != [b'transferring', status, b'commands complete', b'A>']:
            raise RuntimeError(f'{port} {command} unexpected status {screen(folder)!r}')
        if (b if reverse else a).read_bytes() != (second if reverse else first).read_bytes():
            raise RuntimeError(f'{port} {command} modified the source volume')
        if full:
            if b.read_bytes() != second.read_bytes():
                raise RuntimeError(f'{port} {command} did not roll back a full B root')
            continue
        target = first if reverse else second
        tree = folder / (port + '-target')
        tree.mkdir()
        subprocess.run(['fsck.fat', '-n', target], check=True)
        subprocess.run(['mcopy', '-s', '-i', target, '::/', tree], check=True)
        contents = {p.name: p.read_bytes() for p in tree.iterdir() if p.is_file()}
        verify_transfer(port, a if reverse else b, target, contents)
        if not reverse and contents.get('FIRST') != KEEP:
            raise RuntimeError(f'{port} {command} lost the first file on B')
        if size == 1440:
            boot_transfer(folder, port, target)
    print(f'{command} passed FAT{bits}, {sectors} sector(s) per cluster, full root {full}', flush=True)


def replace(folder):
    folder.mkdir()
    disk = folder / 'source.img'
    shutil.copyfile(reference.REFERENCE, disk)
    subprocess.run(['mmd', '-i', disk, '::SRC'], check=True)
    for name in ('IO.SYS', 'MSDOS.SYS'):
        put(disk, 'SRC/' + name, (HOME / name).read_bytes())
    put(disk, 'AUTOEXEC.BAT', b'@echo off\r\nsys a:\\src a:\r\nif errorlevel 1 echo failed\r\necho commands complete\r\n')
    for port in ('reference', *reference.PORTS):
        check_system(folder, port, disk)


def shortage(folder):
    disk = prepare(folder, 12, 1440, 1)
    # leave only one root slot. moving first succeeds, moving command.com
    # fails. every byte moved so far must be restored.
    count = int.from_bytes(disk.read_bytes()[17:19], 'little')
    for i in range(count - 5):
        put(disk, 'F' + str(i), b'')
    before = disk.read_bytes()
    for port in reference.PORTS:
        reference.boot(folder, disk, port)
        if (screen(folder)[-3] != b'No room for system on destination disk'
                or (folder / f'{port}.img').read_bytes() != before):
            raise RuntimeError(f'{port} SYS did not roll back a full root')


def exercise(folder):
    syntax(folder / 'syntax', SYNTAX[:12])
    syntax(folder / 'drives', SYNTAX[12:])
    print(f'{len(SYNTAX) - 2} SYS command diagnostics and levels passed', flush=True)
    if not ORIGINAL:
        print('SYS transfers skipped because the local release build is absent')
        return
    replace(folder / 'replace')
    for layout in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        transfer(folder / str(layout[1]), layout)
    shortage(folder / 'full')
    for layout in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        pair(folder / f'pair-{layout[1]}', layout, 'sys b:')
    pair(folder / 'explicit', (12, 1440, 1), 'sys a: b:')
    pair(folder / 'reverse', (12, 1440, 1), 'sys b: a:')
    pair(folder / 'shortage', (12, 1440, 1), 'sys b:', full=True)
    print('both ports transferred SYS on three FAT layouts, booted DOS and rolled back a full root')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
