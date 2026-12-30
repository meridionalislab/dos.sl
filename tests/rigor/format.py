"""us format on private images. never pass a host device to these tests."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from images import ROOT, receive, guest_ram
from system import HOME, ORIGINAL, put

INVALID = b'Invalid drive specification'
SWITCH = b'Invalid switch - '
MISSING = b'Required parameter missing -'
BAD = b'Parameter format not correct - '
RANGE = b'Parameter value not in allowed range - '
VALUE = b'Parameter value not allowed - '
PARSE = [
    ('', MISSING), (' /?', SWITCH + b' /?'), (' a: /?', SWITCH + b'/?'),
    (' z:', INVALID), (' abc', BAD + b' abc'), (' a: b:', b'Too many parameters - b:'),
    (' /x', SWITCH + b' /x'), (' a: /q', SWITCH + b'/q'), (' z: /f:1440', INVALID),
    (' z: /t:0', RANGE + b'/t:0'), (' z: /t:80', INVALID), (' z: /n:18', INVALID),
    (' z: /bad', SWITCH + b'/bad'), (' z: /s /b', INVALID), (' z: /1 /8 /4', INVALID),
    (' z: /v', INVALID), (' z: /v:', BAD + b'/v:'), (' z: /v:TEST', INVALID),
    (' z: /v:ABCDEFGHIJKL', INVALID), (' z: /s /s', SWITCH + b'/s'),
    (' z: /4 /4', SWITCH + b'/4'), (' z: /1 /1', SWITCH + b'/1'),
    (' z: /8 /8', SWITCH + b'/8'), (' z: /t', MISSING + b' /t'),
    (' z: /t:', BAD + b'/t:'), (' z: /t:foo', BAD + b'/t:foo'),
    (' z: /n', MISSING + b' /n'), (' z: /f', MISSING + b' /f'),
    (' z: /f:640', VALUE + b'/f:640'), (' z: /f:2.88', VALUE + b'/f:2.88'),
    (' z: /f:bad', VALUE + b'/f:bad'), (' z: /f:1.44mb', INVALID),
    (' z: /n:0', RANGE + b'/n:0'), (' z: /v /v:hi', SWITCH + b'/v:hi'),
    (' z: /s:hi', BAD + b'/s:hi'), (' /s', MISSING),
]


def syntax():
    for offset in range(0, len(PARSE), 15):
        cases = [('format' + arg, 0, b'', msg) for arg, msg in PARSE[offset:offset+15]]
        with tempfile.TemporaryDirectory() as work:
            reference.utility_cases(Path(work), 'format', cases)
    print(f'FORMAT passed {len(PARSE)} switch, drive and parameter cases')


READY = b'Insert new diskette for drive B:\r\n\rand press ENTER when ready...'
TERMINATE = b'\rFormat terminated' + b' ' * 51 + b'\r\n'
INCOMPATIBLE = b'\rParameters not compatible\r\n' + TERMINATE
DEVICE = b'\rParameters not supported by drive\r\n' + TERMINATE
NO_ROM = READY + b'\r\r\n\r\n\rParameters not supported\r\n'
PAIR = b'\rMust enter both /T and /N parameters\r\n' + TERMINATE
REFUSE = [
    ('/s /b', INCOMPATIBLE), ('/t:80', PAIR), ('/n:18', PAIR),
    ('/f:1440 /t:80 /n:18', INCOMPATIBLE), ('/1', DEVICE), ('/4', DEVICE),
    ('/8', DEVICE), ('/v /8', INCOMPATIBLE), ('/f:1200', INCOMPATIBLE),
    ('/f:720', NO_ROM), ('/f:1.44mb', NO_ROM), ('/t:80 /n:18', NO_ROM),
]
GEOMETRY = {
    # sectors per cluster, root entries, media, sectors per fat, sectors per track, heads
    160: (1, 64, 254, 1, 8, 1), 180: (1, 64, 252, 2, 9, 1),
    320: (2, 112, 255, 1, 8, 2), 360: (2, 112, 253, 2, 9, 2),
    720: (2, 112, 249, 3, 9, 2), 1200: (1, 224, 249, 7, 15, 2),
    1440: (1, 224, 240, 9, 18, 2),
}


def pair(work, port, lines, answers, kb=1440, source=None):
    work.mkdir()
    disk = work / 'a.img'
    second = work / 'b.img'
    shutil.copyfile(source or reference.REFERENCE, disk)
    if port != 'reference' and source is None:
        subprocess.run(['mdel', '-i', disk, '::FORMAT.COM'], check=True)
    blank = b'\x77' * (kb * 1024)
    second.write_bytes(blank)
    put(disk, 'YES', answers)
    batch = ['@echo off', *lines, 'echo commands complete']
    put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(batch) + '\r\n').encode())
    result = reference.boot(work, disk, port, secondary=second)
    if result.get('FAIL'):
        raise RuntimeError(f'{port} FORMAT error level mismatch {result["FAIL"]!r}')
    return result, work / f'{port}-b.img', blank


def refuse(work, port):
    batch = []
    for i, (options, _) in enumerate(REFUSE):
        batch.extend([f'format b: {options}<yes>g{i}',
                      f'if errorlevel 5 echo high {i}>>fail',
                      f'if not errorlevel 4 echo low {i}>>fail'])
    result, disk, blank = pair(work, port, batch, b'\rn\r')
    if disk.read_bytes() != blank:
        raise RuntimeError(f'{port} formatted B despite a rejected request')
    for i, (options, expected) in enumerate(REFUSE):
        if result.get(f'G{i}') != expected:
            raise RuntimeError(f'{port} FORMAT {options} returned {result.get(f"G{i}")!r}')


def geometry(disk, kb, label):
    b = disk.read_bytes()
    _, entries, media, sectors, _, _ = GEOMETRY[kb]
    bpb = (b[13], b[17], b[21], b[22], b[24], b[26])
    if bpb != GEOMETRY[kb] or int.from_bytes(b[19:21], 'little') != kb * 2:
        raise RuntimeError(f'wrong {kb} KiB BPB {bpb}')
    root = 512 + 1024 * sectors
    data = root + 32 * entries
    if (b[510:512] != b'\x55\xaa' or b[43:54] != label.ljust(11, b' ')
            or b[54:62] != b'FAT12   ' or b[512:515] != bytes([media, 255, 255])
            or b[512:512+sectors*512] != b[512+sectors*512:root]):
        raise RuntimeError(f'wrong {kb} KiB boot record, name or FAT mirrors')
    subprocess.run(['fsck.fat', '-n', disk], check=True, stdout=subprocess.DEVNULL)
    return root, data


def format_b(work, port, options, answers, label, kb=1440):
    command = f'format b: {options}<yes>out'
    result, disk, blank = pair(work, port, [command, 'if errorlevel 1 echo failed>fail'], answers, kb)
    image = bytearray(disk.read_bytes())
    root, data = geometry(disk, kb, label)
    reply = result.get('OUT', b'')
    token = f'{int.from_bytes(image[41:43], "little"):04X}-{int.from_bytes(image[39:41], "little"):04X}'.encode()
    if not reply.startswith(READY) or not reply.endswith(token + b'\r\n\r\n\rFormat another (Y/N)?n\r'):
        raise RuntimeError(f'{port} FORMAT {options} serial or prompt mismatch {reply[-125:]!r}')
    image[39:43] = bytes(4)
    files = 3 if '/s' in options else 2 if '/b' in options else 0
    attr = (39, 39, 32) if files == 3 else (38, 38)
    for i in range(files):
        pos = root + i * 32
        if image[pos+11] != attr[i]:
            raise RuntimeError(f'{port} wrong attribute on file {i}')
        if files == 2:
            size = int.from_bytes(image[pos+28:pos+32], 'little')
            if size != (35000, 37000)[i]:
                raise RuntimeError(f'{port} incorrect /B reservation')
            image[pos+22:pos+26] = bytes(4)
    pos = root + files * 32
    if label != b'NO NAME':
        if image[pos:pos+12] != label.ljust(11, b' ') + b'(':
            raise RuntimeError(f'{port} FORMAT root volume label mismatch')
        image[pos+22:pos+26] = bytes(4)
    if not files and image[data:] != blank[data:]:
        raise RuntimeError(f'{port} unexpectedly cleared old data')
    if files == 2:
        # msfor writes uninitialized memory after its 102-byte warning.
        # the ports must zero the rest of both files.
        for name, prefix in [('IO.SYS', 102), ('MSDOS.SYS', 0)]:
            payload = subprocess.check_output(['mtype', '-i', disk, '::' + name])
            if port != 'reference' and any(payload[prefix:]):
                raise RuntimeError(f'{port} leaked bytes into {name}')
        image[data+102:data+72704] = bytes(72704 - 102)
    if files == 3 and port != 'reference':
        put(disk, 'AUTOEXEC.BAT', b'@echo off\r\nver>version\r\necho commands complete\r\n')
        check = work / 'reboot'
        check.mkdir()
        tree = reference.boot(check, disk, 'reference')
        if tree.get('VERSION') != b'\r\nMS-DOS Version 4.00\r\n':
            raise RuntimeError(f'{port} formatted system failed to boot')
    return reply.replace(token, b'SERIAL'), image


def compare(work):
    for port in ('reference', *reference.PORTS):
        refuse(work / ('refuse-' + port), port)
    print(f'FORMAT refused {len(REFUSE)} incompatible requests with unchanged media')
    for i, (args, answers, label) in enumerate([
            ('/v:abcdefghijkl', b'\rn\r', b'ABCDEFGHIJK'),
            ('', b'\rhello\rn\r', b'HELLO'),
            ('/v', b'\r\rn\r', b'NO NAME'),
            ('/b /v:BOOT', b'\rn\r', b'BOOT'),
            ('/s /v:SYSTEM', b'\rn\r', b'SYSTEM')]):
        wanted = format_b(work / f'{i}-dos', 'reference', args, answers, label)
        for port in reference.PORTS:
            actual = format_b(work / f'{i}-{port}', port, args, answers, label)
            for section, left, right in zip(('output', 'disk'), wanted, actual):
                if left != right:
                    offset = next((i for i, (a, b) in enumerate(zip(left, right)) if a != b),
                                  min(len(left), len(right)))
                    raise RuntimeError(f'{port} {args} {section} differs at {offset}, '
                                       f'{left[offset:offset+32]!r} != {right[offset:offset+32]!r}')
        print(f'FORMAT {args or "with prompted label"} matched DOS messages and disk bytes after clock and /B padding normalization')
    for kb in GEOMETRY:
        if kb != 1440:
            for port in reference.PORTS:
                format_b(work / f'{port}-{kb}', port, '/v:DATA', b'\rn\r', b'DATA', kb)
    print('both ports formatted seven FAT12 geometries')


def interactive(work, port):
    # prove that a refusal or cancellation cannot overwrite either disk.
    disk = work / 'a.img'
    second = work / 'b.img'
    source = (ROOT / 'bin/disk.img').read_bytes()
    disk.write_bytes(source)
    second.write_bytes(source)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
            '-kernel', ROOT / f'bin/{port}.bin', '-display', 'none', '-serial', 'stdio',
            '-monitor', 'none', '-nic', 'none', '-no-reboot', '-append', 'dos-pio-pair',
            '-drive', f'if=ide,index=0,file={disk},format=raw',
            '-drive', f'if=ide,index=2,file={second},format=raw']
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
        def send(data, until=b'A>'):
            guest.stdin.write(data)
            guest.stdin.flush()
            return receive(guest, until)

        try:
            receive(guest, b'A>')
            ready_a = READY.replace(b'B:', b'A:')
            send(b'format a: /v:TEST\r', ready_a)
            send(b'\x03')
            if b'Format Broken' not in send(b'format b: /v:TEST\r\x03'):
                raise RuntimeError(f'{port} did not acknowledge Ctrl-C')
            send(b'format b: /s /v:TEST\r', READY)
            if b'Cannot find System Files' not in send(b'\r'):
                raise RuntimeError(f'{port} failed to check for missing system files')
            if disk.read_bytes() != source or second.read_bytes() != source:
                raise RuntimeError(f'{port} changed a disk after cancellation or missing files')
            send(b'join b: a:\\data\r')
            if b'Cannot format an ASSIGNed, SUBSTed, or JOINed drive.' not in send(b'format b:\r'):
                raise RuntimeError(f'{port} did not protect the attached drive')
            send(b'join b: /d\r')
            if second.read_bytes() != source:
                raise RuntimeError(f'{port} wrote B after a refusal or cancellation')
            send(b'format b: /v:NEW\r', READY)
            send(b'\r', b'Format another (Y/N)?')
            send(b'y', READY)
            send(b'\x03')
            send(b'echo remounted>b:\\new.txt\r')
            send(b'format a: /v:FRESH\r', ready_a)
            send(b'\r', b'Format another (Y/N)?')
            send(b'n')
            send(b'echo first>a:\\first.txt\r')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    for image, label, name, data in [(disk, b'FRESH', 'FIRST.TXT', b'first\r\n'),
                                     (second, b'NEW', 'NEW.TXT', b'remounted\r\n')]:
        geometry(image, 1440, label)
        actual = subprocess.check_output(['mtype', '-i', image, '::' + name])
        if actual != data:
            raise RuntimeError(f'{port} failed to access remounted {label!r}')
    print(f'{port} honored cancellations, blocked joined targets and remounted A and B')


if __name__ == '__main__':
    syntax()
    if ORIGINAL and (HOME / 'FORMAT.COM').is_file():
        with tempfile.TemporaryDirectory() as work:
            compare(Path(work))
            for port in reference.PORTS:
                interactive(Path(work), port)
    else:
        print('FORMAT reference comparisons skipped because the original guest files are absent')
