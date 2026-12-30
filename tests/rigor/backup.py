"""interchange single-disk dos 4.00 backup sets on private guest images."""

from pathlib import Path
import struct
import subprocess
import tempfile

import reference
from chkdsk import put, Volume, word
from diskcopy import pair_boot
from images import ROOT, receive, guest_ram

ERRORS = [
    ('backup', 4, b'', b'No source drive specified'),
    ('backup /?', 4, b'', b'No target drive specified'),
    ('backup a:', 4, b'', b'No target drive specified'),
    ('backup a: b: /z', 4, b'', b'Invalid switch - /z'),
    ('backup a: a:', 4, b'', b'Source and target drives are the same'),
    ('backup x: b:', 4, b'', b'Invalid drive specification'),
    ('restore', 4, b'', b'No source drive specified'),
    ('restore /?', 4, b'', b'No target drive specified'),
    ('restore b:', 4, b'', b'No target drive specified'),
    ('restore a: a:', 4, b'', b'Source and target drives are the same'),
    ('restore z: a:', 4, b'', b'Invalid drive specification'),
    ('restore b: a: /z', 4, b'', b'Invalid switch - /z'),
]
PRESS = b'Press any key to continue . . .'
SOURCE = [b'Insert backup source diskette in drive A:', PRESS]
WARN = [b'Insert backup diskette 01 in drive B:', b'WARNING! Files in the target drive',
        b'B:\\ root directory will be erased', PRESS]
LAST = [b'Insert last backup diskette in drive B:', PRESS]
BEGIN = [b'*** Backing up files to drive B: ***']
TARGET = [b'Insert backup diskette 01 in drive B:', PRESS,
          b'Insert restore target in drive A:', PRESS]
EMPTY = [b'Source does not contain backup files']
FILES = {
    'FIRST.TST': b'\x00\x1a\xfffirst\r\n',
    'LONGNAME.TST': bytes(range(256)) * 6 + b'!',
    'EMPTY.TST': b'',
    'DIR/BETA.TST': b'one' * 43,
    'DIR/SUB/DEPTH.TST': b'last',
}
EXTRA = {'DIR/EXTRA.DAT': b'append\r\n'}
STAMP = b'\x24\x4d\x63\x51'


def read(disk, name):
    return subprocess.check_output(['mtype', '-i', disk, '::' + name])


def entry(volume, name):
    first, end, buf = volume.root, volume.data, volume.buf
    for part in name.split('/'):
        key = ('%-8s%-3s' % (part.partition('.')[0], part.partition('.')[2])).encode()
        p = next(p for p in range(first, end, 32)
                 if buf[p:p+11] == key and not buf[p+11] & 8)
        first = volume.data + (word(buf, p+26) - 2) * volume.unit
        end = first + volume.unit
    return p


def check_files(disk, files, archived=False, bits=12):
    volume = Volume(disk, bits)
    for filename, payload in files.items():
        p = entry(volume, filename)
        attr = (1 if filename == 'FIRST.TST' else 0) | (32 if archived else 0)
        if (volume.buf[p+11] != attr or volume.buf[p+22:p+26] != STAMP
                or read(disk, filename) != payload):
            raise RuntimeError(f'{disk} wrong content, stamp or attributes on {filename}')


def boot_disk(disk, port, seed=False):
    boot = reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img'
    disk.write_bytes(boot.read_bytes())
    if not seed:
        return
    subprocess.run(['mmd', '-i', disk, '::DIR', '::DIR/SUB'], check=True)
    for name, payload in (FILES | EXTRA).items():
        put(disk, name, payload)
    volume = Volume(disk, 12)
    for name in FILES | EXTRA:
        p = entry(volume, name)
        volume.buf[p+22:p+26] = STAMP
        volume.buf[p+11] = 33 if name == 'FIRST.TST' else 32
    disk.write_bytes(volume.buf)


def command(folder, port, cmd, messages, level=0, answers=b'xy'):
    # never point the guest at a provisioning image. only the two
    # disposable paths in this unique temporary directory are writable.
    a, b = folder / 'a.img', folder / 'b.img'
    lines = ['@echo off', 'echo checking', f'{cmd}<YES>RESULT.OUT',
             f'if errorlevel {level + 1} echo unexpected high level']
    if level:
        lines.append(f'if not errorlevel {level} echo unexpected low level')
    lines.append('echo commands complete')
    put(a, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
    put(a, 'YES', answers)
    rows = pair_boot(folder, port, a, b, 'dos-pio-pair')
    expected = [b'checking'] + messages + [b'commands complete', b'A>']
    if rows[-len(expected):] != expected:
        raise RuntimeError(f'{port} {cmd}: expected {expected!r}, saw {rows!r}')
    return read(a, 'RESULT.OUT')


def list_names(files):
    return [b'\\' + name.replace('/', '\\').encode() for name in files]


def check_set(b, files):
    control, data = read(b, 'CONTROL.001'), read(b, 'BACKUP.001')
    # build the expected packed records independently of the two ports.
    header = bytearray(b'\x8bBACKUP  \x01' + bytes(128) + b'\xff')
    payload, previous, directory = bytearray(), None, None
    for name, content in files.items():
        path, _, leaf = name.replace('/', '\\').rpartition('\\')
        if directory != path:
            if previous is not None:
                struct.pack_into('<I', header, previous + 66, len(header))
            previous, directory = len(header), path
            header += struct.pack('<B63sHI', 70, path.encode(), 0, 0xffffffff)
        struct.pack_into('<H', header, previous + 64, word(header, previous + 64) + 1)
        header += struct.pack('<B12sBIHIIH4s', 34, leaf.encode(), 3, len(content), 1,
                              len(payload), len(content), 33 if name == 'FIRST.TST' else 32, STAMP)
        payload += content
    if control != header or data != payload:
        i = next((i for i in range(min(len(control), len(header))) if control[i] != header[i]), None)
        raise RuntimeError(f'wrong 4.00 archive, control mismatch at {i}, data length {len(data)}')
    volume = Volume(b, 12)
    if volume.buf[volume.entry(b'BACKUP  001') + 11] != 40:
        raise RuntimeError('missing BACKUP.001 volume label')
    for name in ('BACKUP.001', 'CONTROL.001'):
        if volume.buf[entry(volume, name)+11] != 33:
            raise RuntimeError(f'wrong attributes on {name}')
    if read(b, 'KEEP/SAFE.BIN') != b'untouched':
        raise RuntimeError('backup erased a subdirectory')
    return control, data


def make_set(folder, port, existing=None):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port, seed=True)
    if existing is None:
        b.write_bytes((ROOT / 'bin/disk.img').read_bytes())
        subprocess.run(['mmd', '-i', b, '::KEEP'], check=True)
        put(b, 'KEEP/SAFE.BIN', b'untouched')
        cmd, prompts, files = r'backup a:\*.tst b: /s /m', WARN, FILES
    else:
        b.write_bytes(existing)
        cmd, prompts, files = r'backup a:\dir\extra.dat b: /a', LAST, EXTRA
    output = command(folder, port, cmd, SOURCE + prompts + BEGIN)
    expected = b'Diskette Number: 01\r\n\r\n' + b'\r\n'.join(list_names(files))
    if output != expected:
        raise RuntimeError(f'{port} {cmd} unexpected output {output!r}')
    check_files(a, files)
    check_set(b, FILES | EXTRA if existing else FILES)
    return b.read_bytes()


def restore(folder, port, source, files, operands=r'a: /s'):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port)
    b.write_bytes(source)
    volume = Volume(b, 12)
    date = word(volume.buf, entry(volume, 'BACKUP.001') + 24)
    stamp = f'{date >> 5 & 15:02}-{date & 31:02}-{1980 + (date >> 9)}'.encode()
    output = command(folder, port, 'restore b: ' + operands, TARGET)
    expected = (b'xy\r\n*** Files were backed up ' + stamp +
                b' ***\r\n\r\n*** Restoring files from drive B: ***\r\nDiskette: 01\r\n' +
                b'\r\n'.join(list_names(files)) + b'\r\n\r\n')
    if output != expected or b.read_bytes() != source:
        raise RuntimeError(f'{port} unexpected restore transcript or source mutation {output!r}')
    check_files(a, files)
    return a.read_bytes()


def rejected(folder, port, source):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port, seed=True)
    b.write_bytes(source)
    output = command(folder, port, r'backup a:\missing.xyz b:', SOURCE, 1)
    if output != b'\r\nWARNING! No files were found to back up\r\n' or b.read_bytes() != source:
        raise RuntimeError(f'{port} changed the target on an empty selection')
    # a read-only target is offered for replacement. answering n must
    # preserve the file, its archive bit and all the source disk bytes.
    prompts = TARGET + [b'WARNING! File FIRST.TST', b'is a read-only file',
                        b'Replace the file (Y/N)?', b'WARNING! No files were found to restore']
    output = command(folder, port, r'restore b: a:\first.tst /p', prompts, 1, b'xyn')
    if not output.endswith(b'n\r\n') or b.read_bytes() != source:
        raise RuntimeError(f'{port} changed the source on decline, or unexpected output {output!r}')
    check_files(a, FILES, archived=True)
    b.write_bytes((ROOT / 'bin/disk.img').read_bytes())
    original = b.read_bytes()
    output = command(folder, port, r'backup a:\*.tst b: /a', SOURCE + LAST +
                     [b'Last backup diskette not inserted'], 4)
    if output or b.read_bytes() != original:
        raise RuntimeError(f'{port} accepted an unlabelled append disk')
    output = command(folder, port, 'restore b: a:', TARGET + EMPTY, 4)
    if output != b'xy' or b.read_bytes() != original:
        raise RuntimeError(f'{port} accepted an empty source')


def safety(folder, port, source):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port, seed=True)
    b.write_bytes(source)
    output = command(folder, port, r'backup a:\*.tst b:', SOURCE + WARN, 3, b'x\x03')
    if output or b.read_bytes() != source:
        raise RuntimeError(f'{port} ignored cancellation')
    check_files(a, FILES, archived=True)
    volume = Volume(b, 12)
    start = volume.data + (word(volume.buf, entry(volume, 'CONTROL.001') + 26) - 2) * volume.unit
    for offset, damage in [(138, b'\0'), (205, struct.pack('<I', 139)), (210, b'..\\EVIL.TST\0'),
                           (229, struct.pack('<I', 0xffffffff)), (227, b'\x02')]:
        bad = bytearray(source)
        bad[start + offset:start + offset + len(damage)] = damage
        b.write_bytes(bad)
        output = command(folder, port, 'restore b: a: /s', TARGET + EMPTY, 4)
        if output != b'xy' or b.read_bytes() != bad:
            raise RuntimeError(f'{port} accepted damaged control field {offset}')
        check_files(a, FILES, archived=True)
    # a late failure after the first file tests the rollback path.
    # a directory called longname.tst must never be replaced with a file.
    boot_disk(a, port)
    put(a, 'FIRST.TST', b'keep')
    subprocess.run(['mmd', '-i', a, '::LONGNAME.TST'], check=True)
    put(a, 'LONGNAME.TST/SAFE.BIN', b'other')
    b.write_bytes(source)
    command(folder, port, 'restore b: a: /s', TARGET + [b'File creation error'], 4)
    if read(a, 'FIRST.TST') != b'keep' or read(a, 'LONGNAME.TST/SAFE.BIN') != b'other':
        raise RuntimeError(f'{port} leaked a partial restore')


def full_volume(folder, port):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port, seed=True)
    b.write_bytes(bytes(720 * 1024))
    subprocess.run(['mkfs.fat', '-F', '12', '-s', '2', '-g', '2/9', b],
                   check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['mmd', '-i', b, '::KEEP'], check=True)
    # leave only enough space for the data, with none for control.001.
    volume = Volume(b, 12)
    put(b, 'KEEP/FILL.BIN', bytes((volume.total - 3) * volume.unit))
    before = bytearray(b.read_bytes())
    cmd = r'backup a:\*.tst b: /s'
    output = command(folder, port, cmd, SOURCE + WARN + [b'Target cannot be used for backup'], 4)
    if output or b.read_bytes() != before:
        raise RuntimeError(f'{port} saved a partial backup on a full volume')
    check_files(a, FILES, archived=True)
    before[volume.fat + volume.stride + 5] ^= 1
    b.write_bytes(before)
    command(folder, port, cmd, [b'Invalid drive specification'], 4)
    if b.read_bytes() != before:
        raise RuntimeError(f'{port} accepted divergent FAT mirrors')
    check_files(a, FILES, archived=True)


def interactive(folder, port):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port)
    boot_disk(b, port)
    put(a, 'ARCHIVE.TST', b'valid bytes\r\n')
    before, press = b.read_bytes(), PRESS + b'\r\n'
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
            '-display', 'none', '-serial', 'stdio', '-monitor', 'none', '-nic', 'none',
            '-no-reboot', '-kernel', ROOT / f'bin/{port}.bin', '-append', 'dos-pio-pair',
            '-drive', f'if=ide,index=0,file={a},format=raw',
            '-drive', f'if=ide,index=2,file={b},format=raw']
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
        def send(key, end):
            guest.stdin.write(key)
            guest.stdin.flush()
            return receive(guest, end)

        try:
            receive(guest, b'A>')
            cmd = b'backup a:\\archive.tst b:\r'
            send(cmd, press)
            if WARN[1] not in send(b'x', press):
                raise RuntimeError(f'{port} skipped the erase warning')
            send(b'\x03', b'A>')
            if b.read_bytes() != before:
                raise RuntimeError(f'{port} changed B after Ctrl-C')
            send(cmd, press)
            send(b'x', press)
            send(b'y', b'A>')
            if b'valid bytes\r\nA>' not in send(b'type b:\\backup.001\r', b'A>'):
                raise RuntimeError(f'{port} failed to publish the B archive')
            send(b'del archive.tst\r', b'A>')
            send(b'restore b: a:\\archive.tst\r', press)
            send(b'x', press)
            send(b'y', b'A>')
            if b'valid bytes\r\nA>' not in send(b'type archive.tst\r', b'A>'):
                raise RuntimeError(f'{port} failed to restore the file')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    if read(a, 'ARCHIVE.TST') != b'valid bytes\r\n':
        raise RuntimeError(f'{port} lost restored bytes at shutdown')


def geometry(folder, port, bits, unit, sectors):
    a, b = folder / 'a.img', folder / 'b.img'
    boot_disk(a, port, seed=True)
    b.write_bytes(bytes(80 * 2 * sectors * 512))
    subprocess.run(['mkfs.fat', '-F', str(bits), '-s', str(unit), '-g', f'2/{sectors}',
                    '-i', '1234ABCD', b], check=True, stdout=subprocess.DEVNULL)
    command(folder, port, r'backup a:\*.tst b: /s', SOURCE + WARN + BEGIN)
    check_files(a, FILES)
    source = b.read_bytes()
    # cold boot from a fresh volume of the same fat class and allocation unit.
    a.write_bytes(bytes(len(source)))
    subprocess.run(['mkfs.fat', '-F', str(bits), '-s', str(unit), '-g', f'2/{sectors}',
                    '-i', '1234ABCD', a], check=True, stdout=subprocess.DEVNULL)
    command(folder, port, 'restore b: a: /s /n', TARGET)
    check_files(a, FILES, bits=bits)
    if b.read_bytes() != source:
        raise RuntimeError('RESTORE modified the archive')
    for disk in (a, b):
        subprocess.run(['fsck.fat', '-n', disk], check=True, stdout=subprocess.DEVNULL)


def exercise(folder):
    reference.utility_cases(folder, 'backup', ERRORS)
    original = reference.REFERENCE.is_file()
    if original:
        source = make_set(folder, 'reference')
        updated = make_set(folder, 'reference', source)
        rejected(folder, 'reference', source)
    else:
        print('No original guest. Skipping US DOS 4.00 BACKUP and RESTORE comparisons.')
        source = make_set(folder, 'assembly')
        updated = make_set(folder, 'native', source)
    for port in reference.PORTS:
        created = make_set(folder, port)
        appended = make_set(folder, port, source)
        reader = 'reference' if original else ('assembly' if port == 'native' else 'native')
        restore(folder, reader, created, FILES)
        restore(folder, reader, appended, FILES | EXTRA)
        restore(folder, port, updated, FILES | EXTRA)
        restore(folder, port, source, {k: v for k, v in FILES.items() if '/' in k}, r'a:\dir\*.tst /s')
        rejected(folder, port, source)
        safety(folder, port, source)
        full_volume(folder, port)
        interactive(folder, port)
        geometry(folder, port, 12, 2, 9)
        geometry(folder, port, 16, 1, 36)
        print(f'{port} passed DOS 4.00 single-disk archive creation, append, restore and rollback')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
