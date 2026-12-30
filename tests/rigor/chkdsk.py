"""check chkdsk accounting, repair effects and us dos diagnostics."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import images
import reference
from dos_services import client

ERR = [
    ('chkdsk /?', b'Invalid switch -  /?'),
    ('chkdsk /f /F', b'Invalid switch -  /F'),
    ('chkdsk /v /v', b'Invalid switch -  /v'),
    ('chkdsk a: /bad', b'Invalid switch -  /bad'),
    ('chkdsk a:/x', b'Invalid switch -  a:/x'),
    ('chkdsk /v:xyz', b'Parameter format not correct -  /v:xyz'),
    ('chkdsk /f:1', b'Parameter format not correct -  /f:1'),
    ('chkdsk z:', b'Invalid drive specification'),
    ('chkdsk 1:', b'Invalid drive specification'),
    ('chkdsk a: foo', b'Too many parameters -  foo'),
    ('chkdsk a=b', b'Invalid keyword -  a=b'),
]
NOTICE = b'Corrections will not be written to disk\r\n'
WARN = b'Errors found, F parameter not specified\r\n' + NOTICE
RUNS = b'\r\nA:\\BETA.BIN Contains 3 non-contiguous blocks\r\n'
CONTIG = b'\r\nAll specified file(s) are contiguous\r\n'


def word(data, offset):
    return struct.unpack_from('<H', data, offset)[0]


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


class Volume:
    """only alter private fixtures. preserve the opposite fat12 nibble."""

    def __init__(self, disk, bits):
        buf = self.buf = bytearray(disk.read_bytes())
        self.bits = bits
        self.unit = word(buf, 11) * buf[13]
        self.fat = word(buf, 14) * 512
        self.stride = word(buf, 22) * 512
        self.root = self.fat + buf[16] * self.stride
        self.data = self.root + (word(buf, 17) + 15) // 16 * 512
        self.total = (len(buf) - self.data) // self.unit
        self.eof = (1 << bits) - 1

    def entry(self, name):
        return next(p for p in range(self.root, self.data, 32) if self.buf[p:p+11] == name)

    def set_link(self, cluster, value):
        offset = (self.bits * cluster) // 8
        shift = (self.bits * cluster) % 8
        for table in range(self.fat, self.root, self.stride):
            p = table + offset
            other = word(self.buf, p) & ~(self.eof << shift)
            struct.pack_into('<H', self.buf, p, other | value << shift)

    def fragment(self):
        # the file spans three clusters. all its bytes are identical.
        self.beta = self.entry(b'BETA    BIN')
        first = self.head = word(self.buf, self.beta + 26)
        self.set_link(first, first + 2)
        self.set_link(first + 2, first + 1)
        self.set_link(first + 1, self.eof)

    def stamp(self):
        p = self.entry(b'HELLO VOL  ')
        struct.pack_into('<HH', self.buf, p + 22, 7 << 5, 40 << 9 | 1 << 5 | 2)


def compare(folder):
    # compare the same batch on a labelled floppy with a known bad sector.
    # an empty output file is already present while each scan takes place.
    lines = ['@echo off', 'echo checking']
    commands = ['chkdsk', 'chkdsk A:', 'CHKDSK/V', 'chkdsk a:/v /f',
                r'chkdsk A:\*.BIN', r'chkdsk sub\inner.dat', 'chkdsk MISSING',
                r'chkdsk NOWHERE\F', 'chkdsk /F', 'chkdsk HIDDEN']
    for i, command in enumerate(commands):
        lines.extend([f'{command}>C{i}.OUT', 'if errorlevel 1 echo unexpected status'])
    lines.append('echo commands complete')
    disk = folder / 'input.img'
    shutil.copyfile(reference.REFERENCE, disk)
    put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
    subprocess.run(['mmd', '-i', disk, '::SUB', '::SUB/NEST'], check=True)
    for name, body in [('SUB/INNER.DAT', b'x' * 513), ('SUB/NEST/EMPTY', b''),
                       ('HIDDEN', b'y' * 1200), ('SYS', b's'), ('BETA.BIN', b'b' * 1400)]:
        put(disk, name, body)
    subprocess.run(['mattrib', '-i', disk, '+h', '::HIDDEN'], check=True)
    subprocess.run(['mattrib', '-i', disk, '+s', '::SYS'], check=True)
    subprocess.run(['mlabel', '-i', disk, '::HELLO VOL'], check=True)
    v = Volume(disk, 12)
    v.stamp()
    v.fragment()
    v.set_link(v.total + 1, v.eof - 8)
    disk.write_bytes(v.buf)

    def outputs(variant):
        result = reference.boot(folder, disk, variant)
        screen = (folder / 'screen').read_bytes()[::2]
        rows = [screen[p:p+80].rstrip() for p in range(0, 2000, 80)]
        if [row for row in rows if row][-6:] != [
                b'checking', b'File not found', b'Path not found',
                b'File not found', b'commands complete', b'A>']:
            raise RuntimeError(f'{variant} unexpected console diagnostics {rows!r}')
        return {f'C{i}.OUT': result[f'C{i}.OUT'] for i in range(len(commands))}

    original = outputs('reference')
    if not (original['C4.OUT'].endswith(RUNS) and original['C5.OUT'].endswith(CONTIG)
            and b'Directory A:\\SUB\\NEST\r\n' in original['C2.OUT']
            and b'512 bytes in bad sectors' in original['C0.OUT']):
        raise RuntimeError('reference CHKDSK did not exercise the intended cases')
    # preserve the entry count, disk order and allocation. replace every
    # byte of the original com file with inert data on the port fixtures.
    slot = v.entry(b'CHKDSK  COM')
    n = struct.unpack_from('<I', v.buf, slot + 28)[0]
    v.buf[slot+8:slot+11] = b'DAT'
    disk.write_bytes(v.buf)
    put(disk, 'CHKDSK.DAT', bytes(n))
    if b'CHKDSK  COM' in disk.read_bytes()[v.root:v.data]:
        raise RuntimeError('original CHKDSK still present')
    # report subtracts the actual psp base. the port loads top-level
    # applications at 1000h, while the reference batch uses 101eh.
    expected = {}
    for key, body in original.items():
        if body.count(b'    589344 bytes free\r\n') != 1:
            raise RuntimeError(f'unexpected reference memory report {body!r}')
        expected[key] = body.replace(b'    589344 bytes free', b'    589824 bytes free').replace(
            b'A:\\CHKDSK.COM\r\n', b'A:\\CHKDSK.DAT\r\n')
    for variant in reference.PORTS:
        if failures := list(reference.differences(variant, expected, outputs(variant))):
            raise RuntimeError('\n'.join(failures))
    print(f'both ports matched {len(commands)} DOS CHKDSK reports allowing for the PSP and renamed file')


ORPHANS = ('recover', 'release', 'collision', 'backwards', 'past-end', 'owned', 'mixed')


def damaged(disk, kind):
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'HELLO VOL', '-F', '12',
                    '-s', '1', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    put(disk, 'BETA.BIN', b'b' * 1200)
    put(disk, 'OTHER.TXT', b'hello')
    if kind == 'collision':
        put(disk, 'FILE0000.CHK', b'existing')
    subprocess.run(['mmd', '-i', disk, '::SUB'], check=True)
    v = Volume(disk, 12)
    v.stamp()
    beta = v.entry(b'BETA    BIN')
    other = v.entry(b'OTHER   TXT')
    a, b = word(v.buf, beta + 26), word(v.buf, other + 26)
    sub = v.data + (word(v.buf, v.entry(b'SUB        ') + 26) - 2) * v.unit
    links = {'range': 3022, 'free': 0, 'bad': 0xff7, 'end': 0xff8, 'reserved': 0xff0}
    if kind == 'sizes':
        struct.pack_into('<I', v.buf, beta + 28, 1)
        struct.pack_into('<I', v.buf, other + 28, 99999)
    elif kind in ('empty', 'invalid'):
        struct.pack_into('<H', v.buf, other + 26, int(kind == 'invalid'))
        v.set_link(b, 0)
    elif kind == 'short':
        v.set_link(a + 1, 0)
        v.set_link(a + 2, 0)
    elif kind in links:
        v.set_link(a + 2, links[kind])
    elif kind == 'dots':
        struct.pack_into('<H', v.buf, sub + 26, 1)
        struct.pack_into('<H', v.buf, sub + 58, 7)
    elif kind in ORPHANS:
        if kind == 'mixed':
            struct.pack_into('<I', v.buf, beta + 28, 1)
        head, tail = (11, 9) if kind == 'backwards' else (9, 11)
        v.set_link(head, tail)
        v.set_link(tail, {'past-end': 3500, 'owned': a + 1}.get(kind, v.eof))
        v.set_link(10, v.eof)
        for cluster in (9, 10, 11):
            start = v.data + (cluster - 2) * v.unit
            v.buf[start:start + v.unit] = bytes([cluster]) * v.unit
    elif kind == 'fragment':
        v.fragment()
    else:
        raise ValueError(kind)
    disk.write_bytes(v.buf)


def repair(folder, kind):
    a, b = folder / 'a.img', folder / 'b.img'
    shutil.copyfile(reference.REFERENCE, a)
    damaged(b, kind)
    before = b.read_bytes()
    lines = ['@echo off', 'echo checking']
    if kind in ORPHANS:
        put(a, 'REPLY', b'n\r\n' if kind == 'release' else b'y\r\n')
    for i, options in enumerate(('B:', 'B: /F', 'B: /F', r'B:\*.BIN')):
        if kind in ORPHANS and i < 2:
            options += ' <reply'
        lines.extend([f'chkdsk {options}>C{i}.OUT', 'echo.', 'if errorlevel 1 echo failed'])
    lines.append('echo commands complete')
    put(a, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())

    def run(variant):
        files = reference.boot(folder, a, variant, secondary=b)
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
        rows = [r for r in rows if r]
        console = rows[rows.index(b'checking'):]
        assert b'failed' not in console, (variant, kind, console)
        out = {f'C{i}.OUT': files[f'C{i}.OUT'] for i in range(4)}
        volume = Volume(folder / f'{variant}-b.img', 12)
        # the two machines read the clock independently. exclude only the
        # four timestamp bytes on entries created by this command.
        if kind in ORPHANS and kind != 'release':
            offset = int(kind == 'collision')
            for n in range(offset, offset + 2):
                p = volume.entry(f'FILE{n:04}CHK'.encode())
                assert before[p] == 0 and word(volume.buf, p + 24) != 0
                volume.buf[p+22:p+26] = bytes(4)
        return out, console, volume.buf

    reports, console, after = run('reference')
    if (after == before) != (kind in ('end', 'fragment')):
        raise AssertionError(f'original DOS repair did not exercise {kind}')
    expected = {key: body.replace(b'    589344 bytes free', b'    589824 bytes free')
                for key, body in reports.items()}
    subprocess.run(['mdel', '-i', a, '::CHKDSK.COM'], check=True)
    for variant in reference.PORTS:
        result, rows, image = run(variant)
        if failures := list(reference.differences(variant, expected, result)):
            raise RuntimeError(kind + '\n' + '\n'.join(failures))
        if rows != console:
            raise RuntimeError(f'{variant} {kind} expected {console}, got {rows}')
        if image != after:
            offset = next(i for i, pair in enumerate(zip(image, after)) if pair[0] != pair[1])
            raise RuntimeError(f'{variant} {kind} changed B differently at byte {offset}')
        subprocess.run(['fsck.fat', '-n', folder / f'{variant}-b.img'], check=True)
    print(f'CHKDSK matched DOS reports, status and final B image for {kind}', flush=True)


def inspect(folder, bits, size, sectors):
    disk = folder / 'test.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'HELLO VOL', '-F', str(bits),
                    '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    unit = sectors * 512
    for name, body in [('AUTOEXEC.BAT', b'@ECHO Startup\r\n'), ('EMPTY.DAT', b''),
                       ('HIDDEN', b'h' * (unit + 1)), ('BETA.BIN', b'b' * (unit * 3 - 1))]:
        put(disk, name, body)
    subprocess.run(['mattrib', '-i', disk, '+h', '::HIDDEN'], check=True)
    subprocess.run(['mmd', '-i', disk, '::SUB', '::SUB/NEST'], check=True)
    put(disk, 'SUB/NEST/INNER.TXT', b'abc')
    v = Volume(disk, bits)
    v.stamp()
    v.fragment()
    v.set_link(v.total + 1, v.eof - 8)
    pristine = bytes(v.buf)
    disk.write_bytes(pristine)
    subprocess.run(['fsck.fat', '-n', disk], check=True)

    def line(number, text):
        return f'{number:10} {text}\r\n'.encode()

    def report(error=b'', free=v.total-10, users=5, recovered=b'', files=4, dirs=2):
        return (b'\r\nVolume HELLO VOL   created 01-02-2020 12:07a\r\n'
                b'Volume Serial Number is 1234-ABCD\r\n' + error + b'\r\n'
                + line(v.total * unit, 'bytes total disk space')
                + line(2 * unit, 'bytes in 2 hidden files')
                + line(2 * unit, f'bytes in {dirs} directories')
                + line(users * unit, f'bytes in {files} user files') + recovered
                + line(unit, 'bytes in bad sectors')
                + line(free * unit, 'bytes available on disk') + b'\r\n'
                + line(unit, 'bytes in each allocation unit')
                + line(v.total, 'total allocation units on disk')
                + line(free, 'available allocation units on disk') + b'\r\n'
                + line(655360, 'total bytes memory') + line(589824, 'bytes free'))

    def check(cases, expected=None):
        disk.write_bytes(v.buf)
        for port in reference.PORTS:
            actual = images.boot(folder, disk, cases, port)
            if actual != (v.buf if expected is None else expected) or disk.read_bytes() != v.buf:
                raise RuntimeError(f'{port} CHKDSK made unexpected changes')

    check([(b'chkdsk', report()), (b'chkdsk /f', report()),
           (b'chkdsk a:*.bin', report() + RUNS),
           (b'chkdsk sub\\nest\\*.txt', report() + CONTIG),
           (b'chkdsk empty.dat', report() + CONTIG),
           (b'if errorlevel 1 echo failed', b'')])
    # deliberately damaged images never leave this temporary directory.
    path = b'A:\\BETA.BIN\r\n'
    message = path + b'   Allocation error, size adjusted\r\n'
    struct.pack_into('<I', v.buf, v.beta + 28, 1)
    check([(b'chkdsk', report(WARN + b'\r\n' + message))])
    resized = bytearray(pristine)
    struct.pack_into('<I', resized, v.beta + 28, 3 * unit)
    check([(b'chkdsk /f', report(message)), (b'if errorlevel 1 echo failed', b''),
           (b'chkdsk', report())], resized)
    v.buf[:] = pristine
    v.set_link(v.head + 1, 0)
    truncated = path + b'   Has invalid allocation unit, file truncated\r\n'
    check([(b'chkdsk /f', report(truncated)), (b'chkdsk', report())], pristine)
    v.buf[:] = pristine
    v.set_link(v.head + 1, v.head)
    loop = path + f'   Is cross linked on allocation unit {v.head}\r\n'.encode()
    check([(b'chkdsk', report(WARN + b'\r\n' + loop))])
    # a late cycle must veto an otherwise repairable earlier entry.
    empty = v.entry(b'EMPTY   DAT')
    struct.pack_into('<I', v.buf, empty + 28, 1)
    check([(b'chkdsk /f', report(NOTICE + b'\r\n' + loop)),
           (b'if errorlevel 255 echo unchanged', b'unchanged\r\n')])
    v.buf[:] = pristine
    # a volume label cannot also be a directory. never follow its head.
    v.buf[empty + 11] = 24
    struct.pack_into('<H', v.buf, empty + 26, 65534)
    malformed = b'A:\\EMPTY.DAT\r\n   Invalid sub-directory entry\r\n'
    check([(b'chkdsk /f', report(NOTICE + b'\r\n' + malformed, files=3, dirs=3)),
           (b'if errorlevel 255 echo unchanged', b'unchanged\r\n')])
    v.buf[:] = pristine
    v.set_link(v.total - 1, v.total)
    v.set_link(v.total, v.eof)
    lost = b'   2 lost allocation units found in 1 chains.\r\n'
    question = b'\r\n\r\nConvert lost chains to files (Y/N)?'
    preview = WARN + b'\r\n' + lost + question
    status = (b'if errorlevel 255 echo unchanged', b'unchanged\r\n')
    check([(b'chkdsk <empty.dat', report(preview, free=v.total-12)),
           (b'chkdsk /f <empty.dat', report(lost + question, free=v.total-12)), status])
    start = v.data + (v.head - 2) * unit
    v.buf[start:start+3] = b'n\r\n'
    freed = bytearray(pristine)
    freed[start:start+3] = b'n\r\n'
    check([(b'chkdsk <beta.bin', report(preview + b'n\r\r\n' +
            line(unit * 2, 'bytes disk space would be freed'), free=v.total-12))])
    check([(b'chkdsk /f <beta.bin', report(lost + question + b'n\r\r\n' +
            line(unit * 2, 'bytes disk space freed'))), (b'chkdsk', report())], freed)
    v.buf[start] = 3
    check([(b'chkdsk /f <beta.bin', report(lost + question, free=v.total-12)), status])
    v.buf[start] = ord('y')
    saved = line(unit * 2, 'bytes in 1 recovered files')
    disk.write_bytes(v.buf)
    for port in reference.PORTS:
        result = images.boot(folder, disk, [(b'chkdsk /f <beta.bin', report(
            lost + question + b'y\r\r\n', free=v.total-12, recovered=saved))], port)
        entry = result.index(b'FILE0000CHK', v.root, v.data)
        stamp = result[entry+22:entry+26]
        expected = bytearray(v.buf)
        expected[entry:entry+32] = b'FILE0000CHK' + bytes(11) + stamp + struct.pack(
            '<HI', v.total - 1, unit * 2)
        if expected != result or not word(stamp, 2):
            raise RuntimeError(f'{port} failed to preserve the recovered file')
        disk.write_bytes(result)
        subprocess.run(['fsck.fat', '-n', disk], check=True)
        if images.boot(folder, disk, [(b'chkdsk', report(
                free=v.total-12, users=7, files=5))], port) != result:
            raise RuntimeError(f'{port} changed the recovered volume on reboot')
        disk.write_bytes(v.buf)
    v.set_link(v.total, v.total - 1)
    check([(b'chkdsk /f', report(lost, free=v.total-12)), status])
    # cancellation and refusal must not publish the unrelated size fix.
    v.set_link(v.total, v.eof)
    struct.pack_into('<I', v.buf, v.beta + 28, 1)
    check([(b'chkdsk /f <empty.dat', report(message + lost + question, free=v.total-12)), status])
    # keep redirected input readable. the pending fix is now empty.dat.
    struct.pack_into('<I', v.buf, v.beta + 28, unit * 3 - 1)
    struct.pack_into('<I', v.buf, empty + 28, 1)
    added = 0
    for p in range(v.root, v.data, 32):
        if v.buf[p] == 0:
            v.buf[p:p+11] = f'F{added:07}DAT'.encode()
            added += 1
    full = (b'   Insufficient room in root directory\r\n'
            b'   Move files from root directory and repeat CHKDSK\r\n\r\n')
    check([(b'chkdsk /f <beta.bin', report(lost + question + b'y\r\r\n' + full,
                                         free=v.total-12, files=4+added)), status])
    disk.write_bytes(pristine)
    put(disk, 'MIRROR.COM', client(folder, 'chk_mirror'))
    v = Volume(disk, bits)
    struct.pack_into('<I', v.buf, v.entry(b'BETA    BIN') + 28, 1)
    mismatch = bytearray(v.buf)
    mismatch[v.fat + v.stride + 511] ^= 1
    check([(b'mirror', b''), (b'if errorlevel 1 echo failed', b''),
           (b'chkdsk /f', NOTICE), (b'if errorlevel 255 echo unchanged', b'unchanged\r\n')], mismatch)
    print(f'both kernels passed CHKDSK accounting and repairs on FAT{bits}, {sectors} sector(s) per cluster')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=images.ROOT / 'bin', prefix='chkdsk-') as name:
        reference.utility_cases(Path(name), 'chkdsk', [(cmd, 0, b'', msg) for cmd, msg in ERR])
    if reference.REFERENCE.is_file():
        with tempfile.TemporaryDirectory(dir=images.ROOT / 'bin', prefix='chkdsk-') as name:
            compare(Path(name))
        for case in ('sizes', 'short', 'invalid', 'empty', 'dots', 'free', 'reserved',
                     'bad', 'range', 'end', 'fragment', *ORPHANS):
            with tempfile.TemporaryDirectory(dir=images.ROOT / 'bin', prefix='chkdsk-') as name:
                repair(Path(name), case)
    else:
        print('original CHKDSK comparisons skipped, no reference floppy')
    for layout in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        with tempfile.TemporaryDirectory(dir=images.ROOT / 'bin', prefix='chkdsk-') as name:
            inspect(Path(name), *layout)
