"""check recover only on private volumes, including injected ata read errors."""

from pathlib import Path
import shutil
import socket
import struct
import subprocess
import tempfile

import images
import persist
import reference
from chkdsk import Volume, put, word

PROMPT = b'\r\nPress any key to begin recovery of the\r\nfile(s) on drive A:\r\n\r\n'
INVALID = b'\r\nInvalid drive or file name\r\n'
MISSING = b'File not found\r\n'
FAULT = b'\r\nCannot read file allocation table\r\n'
ALIAS = b'\r\nCannot RECOVER an ASSIGNed or SUBSTed drive\r\n'
FULL = b'\r\nWARNING - directory full\r\n'
STATUS = b'if errorlevel 1 echo unexpected status'
LAYOUTS = ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1))
PROGRAM = reference.REFERENCE.with_name('RECOVER.COM')
ORIGINAL = PROGRAM.is_file() and reference.REFERENCE.is_file()
SYNTAX = [
    ('', INVALID), ('z:', INVALID), (r'z:\file', INVALID),
    ('/?', b'Invalid switch -  /?'), ('one.txt/q', b'Invalid switch -  one.txt/q'),
    ('one.txt other', b'Too many parameters -  other'),
    ('one.txt,extra', b'Too many parameters -  one.txt,extra'),
    ('a=b', b'Invalid keyword -  a=b'), ('"one.txt"', b'Parameter format not correct -  "one.txt"'),
    ('+', b'Parameter format not correct -  +'), (';', b'Parameter format not correct -  ;'),
]


def recovered(current, original=None):
    if original is None:
        original = current
    return f'\r\n{current} of {original} bytes recovered\r\n'.encode()


HEALTHY = [
    ('one.txt', recovered(4)), ('a:one.txt', recovered(4)), ('*.*', recovered(4)),
    ('*.txt', recovered(4)), ('one.*', recovered(4)), ('big.dat', recovered(67123)),
    ('ro', recovered(8)), ('empty', recovered(0)), ('missing', MISSING),
    ('hid', MISSING), ('sys', MISSING), ('sub', MISSING),
    (r'sub\unique', recovered(6)), (r'\data\sub\unique', recovered(6)),
    (r'a:\data\sub\two.dat', recovered(10)),
    (r'bad\two.dat', recovered(3)), ('sub\\', INVALID), (r'sub\*.dat', recovered(10)),
]


def populate(disk):
    subprocess.run(['mmd', '-i', disk, '::DATA', '::DATA/SUB'], check=True)
    for name, value in [('ONE.TXT', b'good'), ('TWO.DAT', b'two'), ('RO', b'readonly'),
                        ('EMPTY', b''), ('BIG.DAT', bytes(67123)), ('SUB/TWO.DAT', b'older-than'),
                        ('SUB/UNIQUE', b'nested'), ('HID', b'hi'), ('SYS', b'system'), ('YES', b'y')]:
        put(disk, 'DATA/' + name, value)
    for name, flag in [('RO', '+r'), ('HID', '+h'), ('SYS', '+s')]:
        subprocess.run(['mattrib', '-i', disk, flag, '::DATA/' + name], check=True)


def format_disk(disk, bits, size, sectors):
    # the fat16 image also fits a chs partition inside a throwaway ide disk.
    args = ['mkfs.fat', '--invariant', '-F', str(bits), '-s', str(sectors)]
    if bits == 16:
        disk.write_bytes(bytes((8 * 16 * 63 - 63) * 512))
        args += ['-a', '-R', '1', '-g', '16/63', '-h', '63', disk]
    else:
        args += ['-C', disk, str(size)]
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL)
    if bits == 16:
        with disk.open('r+b') as out:
            out.seek(3)
            out.write(b'MSDOS4.0')


def verify(disk):
    subprocess.run(['fsck.fat', '-n', disk], check=True, stdout=subprocess.DEVNULL)


def original_disk(folder):
    disk = folder / 'boot.img'
    shutil.copyfile(reference.REFERENCE, disk)
    put(disk, 'RECOVER.COM', PROGRAM.read_bytes())
    return disk


def check_screen(folder, expected):
    cells = (folder / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
    lines = [row for row in rows if row]
    wanted = [b'RECOVER check'] + [s for s in expected.splitlines() if s] + [b'commands complete', b'A>']
    if lines[-len(wanted):] != wanted:
        raise RuntimeError(f'unexpected RECOVER screen {rows!r}')


def original_files(folder):
    # dos writes back a cached fat after the prompt. leave stdout on
    # the console so redirection cannot allocate a cluster mid-scan.
    for i in range(0, len(HEALTHY), 3):
        work = folder / f'original-{i}'
        work.mkdir()
        disk = original_disk(work)
        populate(disk)
        batch = [b'@echo off', b'path a:\\', b'cd data', b'echo RECOVER check']
        expected = b''
        for name, result in HEALTHY[i:i+3]:
            batch.extend([f'recover {name}<yes'.encode(), STATUS])
            expected += PROMPT + result
        batch.append(b'echo commands complete')
        put(disk, 'AUTOEXEC.BAT', b'\r\n'.join(batch) + b'\r\n')
        reference.boot(work, disk, 'reference')
        check_screen(work, expected)


def rebuild_root(v, out):
    # derive the expected directory by following each head forward,
    # independently of the kernels' reverse scans.
    def link(i):
        bit = v.bits * i
        return word(v.buf, v.fat + bit // 8) >> (bit % 8) & v.eof

    links = {i: link(i) for i in range(2, v.total + 2) if link(i) not in (0, v.eof - 8)}
    chains = []
    for head in links.keys() - set(links.values()):
        tail, count = head, 1
        while links[tail] < v.eof - 7:
            tail, count = links[tail], count + 1
        chains.append((tail, head, v.unit * count))
    if out is None:
        return f'\r\n{len(chains)} file(s) recovered\r\n'.encode()
    expected = v.buf.copy()
    expected[v.root:v.data] = b'\xe5' * (v.data - v.root)
    for i, (_, head, length) in enumerate(sorted(chains)):
        pos = v.root + i * 32
        date = word(out, pos + 24)
        if not (1 <= date & 31 <= 31 and 1 <= (date >> 5) & 15 <= 12):
            raise RuntimeError('invalid recovery date')
        struct.pack_into('<11s11x4sHI', expected, pos, f'FILE{i+1:04d}REC'.encode(),
                         out[pos+22:pos+26], head, length)
    if out != expected:
        first = next(i for i, (a, b) in enumerate(zip(out, expected)) if a != b)
        raise RuntimeError(f'wrong drive recovery at offset {first}, expected {expected[first]}, got {out[first]}')


def drives(folder, layout):
    bits, size, sectors = layout
    disk = folder / 'drive.img'
    format_disk(disk, *layout)
    populate(disk)
    put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    put(disk, 'BETA.BIN', bytes([17]) * (sectors * 1024 + 11))
    v = Volume(disk, bits)
    v.fragment()
    # recover a chain with no directory entry and skip a bad sector.
    v.set_link(v.total + 1, v.eof - 8)
    v.set_link(v.total, v.total - 2)
    v.set_link(v.total - 2, v.eof)
    disk.write_bytes(v.buf)
    result = rebuild_root(v, None)
    if ORIGINAL and bits == 16:
        out = original_ide(folder, v, b'c:', result)
        rebuild_root(v, out)
    for port in reference.PORTS:
        cases = [(b'cd data', b'')]
        for arg, output in HEALTHY:
            cases.extend([(f'recover {arg}<yes'.encode(), PROMPT + output), (STATUS, b'')])
        cases.extend([(b'assign b=a', b''), (b'recover b:one.txt<yes', ALIAS),
                      (b'assign', b''), (b'subst d: a:\\data', b''),
                      (b'recover d:one.txt<yes', ALIAS),
                      (b'recover a:<yes', PROMPT + result), (STATUS, b''),
                      (b'cd', b'A:\\\r\n'), (b'subst', b'')])
        out = images.boot(folder, disk, cases, port)
        rebuild_root(v, out)
        repaired = folder / f'{port}.img'
        repaired.write_bytes(out)
        verify(repaired)
        if disk.read_bytes() != v.buf:
            raise RuntimeError(f'{port} changed the source image')
    print(f'RECOVER passed files and drive reconstruction on FAT{bits}, {sectors} sector(s) per unit')


def invalid(folder):
    disk = folder / 'invalid.img'
    format_disk(disk, *LAYOUTS[0])
    put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    put(disk, 'YES', b'y')
    put(disk, 'GOOD.TXT', b'preserve this file\r\n')
    put(disk, 'EMPTY', b'')
    put(disk, 'BREAK', b'\x03')
    clean = disk.read_bytes()
    for port in reference.PORTS:
        cancelled = [(b'recover a:<empty', PROMPT), (b'recover a:<break', PROMPT),
                     (b'recover a:,<yes', INVALID)]
        if images.boot(folder, disk, cancelled, port) != clean:
            raise RuntimeError(f'{port} changed a disk without confirmation')
        # replacing the root would invalidate the shell's output slot.
        cases = [(b'recover a:<yes>out', b'\r\nCannot write file allocation table\r\n'),
                 (b'type good.txt', b'preserve this file\r\n'),
                 (b'recover good.txt<yes>out', b''), (b'type out', PROMPT + recovered(20))]
        out = images.boot(folder, disk, cases, port)
        check = folder / f'{port}-redirect.img'
        check.write_bytes(out)
        verify(check)
    for fault in ('cycle', 'cross', 'free', 'full', 'mirror'):
        disk.write_bytes(clean)
        v = Volume(disk, 12)
        i = v.total - 240
        if fault == 'cycle':
            v.set_link(i, i + 1)
            v.set_link(i + 1, i)
        elif fault == 'cross':
            v.set_link(i, i + 2)
            v.set_link(i + 1, i + 2)
            v.set_link(i + 2, v.eof)
        elif fault == 'free':
            v.set_link(i, i + 1)
        elif fault == 'full':
            for j in range(225):
                v.set_link(i + j, v.eof)
        else:
            v.buf[v.fat + v.stride + 9] ^= 1
        disk.write_bytes(v.buf)
        cases = [] if fault == 'mirror' else [(b'recover a:<yes', PROMPT + (FULL if fault == 'full' else FAULT))]
        for port in reference.PORTS:
            if images.boot(folder, disk, cases, port) != v.buf:
                raise RuntimeError(f'{port} changed a disk with {fault}')


def inject(folder, disk, lba, retry=False, armed=False):
    # the port reads the complete disk at boot. arm the fault with the
    # first write by autoexec, after the volume is in memory.
    debug = folder / 'read.conf'
    gate = '' if armed else '[set-state]\nevent = "write_aio"\nstate = "1"\nnew_state = "2"\n'
    debug.write_text(gate + f'''[inject-error]
event = "read_aio"
state = "{1 if armed else 2}"
errno = "5"
sector = "{lba}"
once = "{'on' if retry else 'off'}"
immediately = "on"
''')
    return f'blkdebug:{debug}:{disk}'


def original_ide(folder, v, argument, expected, bad=None, retry=False):
    # boot the original on a: and recover a separate fat16 partition
    # on c:. the system floppy and command processor survive a root rebuild.
    boot = original_disk(folder)
    put(boot, 'YES', b'y')
    batch = [b'@echo off', b'echo RECOVER check', b'recover ' + argument + b'<yes',
             STATUS, b'echo commands complete']
    put(boot, 'AUTOEXEC.BAT', b'\r\n'.join(batch) + b'\r\n')
    disk = folder / 'ide.img'
    mbr = bytearray(63 * 512)
    struct.pack_into('<BBBBBBBBII', mbr, 446, 128, 1, 1, 0, 4, 15, 63, 7, 63, len(v.buf) // 512)
    mbr[510:512] = b'\x55\xaa'
    disk.write_bytes(mbr + v.buf)
    source = disk if bad is None else inject(folder, disk, 63 + bad, retry, armed=True)
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', '64M',
            '-display', 'none', '-serial', 'null', '-boot', 'a', '-monitor', 'none', '-qmp', 'stdio',
            '-drive', f'if=floppy,format=raw,file={boot}',
            '-drive', f'if=ide,index=0,format=raw,file={source}', '-nic', 'none', '-no-reboot']
    host, machine = socket.socketpair()
    with host, machine, subprocess.Popen(args, stdin=machine, stdout=machine) as guest:
        machine.close()
        host.settimeout(5)
        try:
            with host.makefile('rwb') as channel:
                reference.wait_prompt(channel, folder / 'screen', 'reference')
                reference.monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()
    check_screen(folder, PROMPT.replace(b'A:', b'C:') + expected)
    return disk.read_bytes()[len(mbr):]


def expected_repair(v, block, original=False):
    # dos leaves a stale head after the first cluster fails, and deducts
    # an entire unit on a short final read. both ports preserve every
    # remaining byte and make the chain accessible in these two cases.
    head = word(v.buf, v.entry(b'BETA    BIN') + 26)
    good = [i for i in range(3) if i != block]
    kept = 2 * v.unit + 111 - (v.unit if original or block < 2 else 111)
    v.set_link(head + block, v.eof - 8)
    v.set_link(head + good[0], head + good[1])
    v.set_link(head + good[1], v.eof)
    struct.pack_into('<HI', v.buf, v.entry(b'BETA    BIN') + 26,
                     head if original else head + good[0], kept)
    return kept


def bad_sector(folder, layout, mode):
    bits, _, sectors = layout
    disk = folder / 'fault.img'
    format_disk(disk, *layout)
    chunks = [b'A' * (sectors * 512), b'B' * (sectors * 512), b'C' * 111]
    if mode == 'single':
        chunks = [b'X' * 111]
    put(disk, 'BETA.BIN', b''.join(chunks))
    put(disk, 'YES', b'y')
    put(disk, 'GATE', b'g')
    put(disk, 'AUTOEXEC.BAT', b'@attrib +r gate\r\n')
    v = Volume(disk, bits)
    slot = v.entry(b'BETA    BIN')
    head = word(v.buf, slot + 26)
    if mode == 'shared':
        alias = slot + 128
        v.buf[alias:alias+32] = b'TWIN    BIN' + v.buf[slot+11:slot+32]
        disk.write_bytes(v.buf)
    block = {'single': 0, 'first': 0, 'middle': 1, 'last': 2, 'retry': 1, 'shared': 1}[mode]
    bad = v.data // 512 + (head - 2 + block) * sectors + sectors - 1
    total = sum(map(len, chunks))
    retry = mode == 'retry'
    if ORIGINAL and bits == 16 and mode != 'shared':
        test = Volume(disk, bits)
        count = total if retry else expected_repair(test, block, original=True)
        actual = original_ide(folder, v, b'c:beta.bin', recovered(count, total), bad, retry)
        if actual != test.buf:
            raise RuntimeError(f'original RECOVER changed unexpected bytes on {mode} fault')

    before = disk.read_bytes()
    v.buf[v.entry(b'GATE       ') + 11] |= 1
    if mode == 'shared':
        result = FAULT
    elif mode == 'single':
        v.set_link(head, v.eof - 8)
        struct.pack_into('<HI', v.buf, slot + 26, 0, 0)
        result = recovered(0, total)
    else:
        count = total if retry else expected_repair(v, block)
        result = recovered(count, total)
    for port in reference.PORTS:
        disk.write_bytes(before)
        volume = inject(folder, disk, bad, retry)
        persist.run(volume, port, [(b'recover beta.bin<yes', PROMPT + result), (STATUS, b'')])
        out = disk.read_bytes()
        if out != v.buf:
            i = next(i for i, (a, b) in enumerate(zip(out, v.buf)) if a != b)
            raise RuntimeError(f'{port} changed the wrong byte on {mode} read fault at {i}')
        if mode != 'shared':
            data = b''.join(c for i, c in enumerate(chunks) if retry or i != block)
            persist.verify(disk, 'BETA.BIN', data)
            if mode == 'middle':
                persist.run(disk, port, [(b'recover beta.bin<yes', PROMPT + recovered(len(data)))])
                if disk.read_bytes() != out:
                    raise RuntimeError(f'{port} changed the recovered chain on reboot')
    print(f'RECOVER passed {mode} fault on FAT{bits}, {sectors} sector(s) per unit')


def exercise(folder):
    syntax = [('recover ' + arg, 0, b'', message.strip()) for arg, message in SYNTAX]
    reference.utility_cases(folder, 'RECOVER', syntax, original=ORIGINAL)
    if ORIGINAL:
        original_files(folder)
    for layout in LAYOUTS:
        work = folder / f'drive-{layout[1]}'
        work.mkdir()
        drives(work, layout)
    invalid(folder)
    scenarios = [('middle', 'shared'), ('middle', 'single'), ('middle', 'first', 'last', 'retry')]
    for layout, modes in zip(LAYOUTS, scenarios, strict=True):
        for mode in modes:
            work = folder / f'{mode}-{layout[1]}'
            work.mkdir()
            bad_sector(work, layout, mode)
    if ORIGINAL:
        print('Compared RECOVER to US MS-DOS 4.00 on A: and a disposable FAT16 C: partition')
    else:
        print('Skipped the original RECOVER comparison because the rebuilt utility or floppy was absent')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
