"""us diskcomp and diskcopy on disposable raw diskette images."""

from pathlib import Path
import socket
import subprocess
import tempfile

import reference
from chkdsk import put
from images import ROOT, receive, guest_ram
from persist import run, verify

COMP = b'Do not specify filename(s)\r\nCommand format: DISKCOMP d: d: [/1][/8]\n\r'
COPY = b'Do not specify filename(s)\r\nCommand Format: DISKCOPY d: d: [/1]\r\n'
INVALID = (b'\r\nInvalid drive specification\r\nSpecified drive does not exist\r\n'
           b'or is non-removable\r\n')
ERR = [
    ('diskcomp /?', 1, COMP, b'Invalid switch -  /?'),
    ('diskcopy /v', 1, COPY, b'Invalid switch -  /v'),
    ('diskcomp a:/x', 1, COMP, b'Invalid switch - /x'),
    ('diskcopy a: /8', 1, COPY, b'Invalid switch - /8'),
    ('diskcomp /8/8', 1, COMP, b'Invalid switch - /8'),
    ('diskcopy /1 /1', 1, COPY, b'Invalid switch - /1'),
    ('diskcomp /1:1', 1, COMP, b'Parameter format not correct -  /1:1'),
    ('diskcomp foo', 1, COMP, b'Parameter format not correct -  foo'),
    ('diskcopy 1:', 1, COPY, b'Parameter format not correct -  1:'),
    ('diskcomp a:=b:', 1, COMP, b'Invalid keyword -  a:=b:'),
    ('diskcopy a: b: c:', 1, COPY, b'Too many parameters - c:'),
    ('diskcomp c:', 1, INVALID, b''),
    ('diskcopy z:', 1, INVALID, b''),
]
PRESS = b'\r\nPress any key to continue . . .\r\n'
FIRST = b'\r\nInsert FIRST diskette in drive A:\r\n'
SECOND = b'\r\nInsert SECOND diskette in drive A:\r\n'
OK = b'\r\nCompare OK\r\n'
COMPARE = b'\r\nCompare another diskette (Y/N) ?n\r\n'
AGAIN = b'\r\nCopy another diskette (Y/N)? n\r\n'
BAD = b'\r\nDrive types or diskette types\r\nnot compatible\r\n'
END = b'\r\nCopy process ended\r\n'
FORMAT = b'\r\nFormatting while copying\r\n'


def pair_boot(folder, port, a, b, mode):
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
            '-display', 'none', '-serial', 'null', '-monitor', 'none', '-qmp', 'stdio',
            '-nic', 'none', '-no-reboot']
    if port == 'reference':
        args += ['-boot', 'a', '-drive', f'if=floppy,index=0,file={a},format=raw',
                 '-drive', f'if=floppy,index=1,file={b},format=raw']
    else:
        args += ['-kernel', ROOT / f'bin/{port}.bin', '-append', mode,
                 '-drive', f'if=ide,index=0,file={a},format=raw',
                 '-drive', f'if=ide,index=2,file={b},format=raw']
    screen = folder / 'screen'
    host, machine = socket.socketpair()
    with host, machine, subprocess.Popen(args, stdin=machine, stdout=machine) as guest:
        machine.close()
        host.settimeout(5)
        try:
            with host.makefile('rwb') as channel:
                reference.wait_prompt(channel, screen, port)
                reference.monitor(channel, 'quit')
            guest.wait(timeout=5)
        finally:
            if guest.poll() is None:
                guest.kill()
                guest.wait()
    cells = screen.read_bytes()[::2]
    return [row for i in range(0, 2000, 80) if (row := cells[i:i+80].rstrip())]


def insert(copy, reverse=False):
    first, second = (b'SOURCE', b'TARGET') if copy else (b'FIRST', b'SECOND')
    src, dst = (b'B', b'A') if reverse else (b'A', b'B')
    return (b'\r\nInsert ' + first + b' diskette in drive ' + src + b':\r\n'
            b'\r\nInsert ' + second + b' diskette in drive ' + dst + b':\r\n' + PRESS)


def status(copy, sides=2, sectors=18):
    if copy:
        return f'\r\nCopying 80 tracks\r\n{sectors} Sectors/Track, {sides} Side(s)\r\n'.encode()
    return f'\r\nComparing 80 tracks\r\n{sectors} sectors per track, {sides} side(s)\r\n'.encode()


def serial(data):
    high = int.from_bytes(data[41:43], 'little')
    low = int.from_bytes(data[39:41], 'little')
    return f'\r\nVolume Serial Number is {high:04X}-{low:04X}\r\n'.encode()


def difference(side, track):
    return f'\r\nCompare error on\r\nside {side}, track {track}\r\n'.encode()


def check_rows(port, command, rows, expected):
    lines = [line for line in expected.splitlines() if line] + [b'commands complete', b'A>']
    if rows[-len(lines):] != lines:
        raise RuntimeError(f'{port} {command} expected {lines!r}, saw {rows!r}')


def pair(folder, port, command, expected, *, blank=False, reverse=False, answers=b' n',
         copy=False, first_side=False, mode='dos-pio-pair', bad_fat=False, short=False):
    a, b = folder / 'a.img', folder / 'b.img'
    source = reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img'
    a.write_bytes(source.read_bytes())
    # no result file touches either medium during the physical comparison.
    # a mismatch in us 4.00 still exits with status zero.
    expect_level = 1 if mode == 'dos-pio' else 0
    batch = (f'@echo off\r\n{command}<YES\r\n'
             f'if errorlevel {expect_level + 1} echo unexpected level\r\n'
             'echo commands complete\r\n')
    put(a, 'AUTOEXEC.BAT', batch.encode())
    put(a, 'YES', answers)
    original = a.read_bytes()
    target = bytearray(original)
    # differences include the serial, two offsets on the same head, a
    # sector past /8, the second head and the very last physical byte.
    for index in (39, 78 * 18432 + 5000, 78 * 18432 + 5001, 78 * 18432 + 12000, -1):
        target[index] ^= 1
    if blank:
        target = bytes(len(original))
    if short:
        target = target[:len(original) // 2]
    if bad_fat:
        target[513] ^= 1
    b.write_bytes(target)
    rows = pair_boot(folder, port, a, b, mode)
    actual_a, actual_b = a.read_bytes(), b.read_bytes()
    if copy:
        dst, src = (actual_a, target) if reverse else (actual_b, original)
        desired = bytearray(original if reverse else target)
        for offset in range(0, len(src), 18 * 512 * 2):
            end = offset + 18 * 512 * (1 if first_side else 2)
            desired[offset:end] = src[offset:end]
        if dst[39:43] == src[39:43]:
            raise RuntimeError(f'{port} failed to regenerate the serial')
        desired[39:43] = dst[39:43]
        if reverse:
            original = desired
        else:
            target = desired
        expected += serial(dst) + AGAIN
        if not first_side:
            subprocess.run(['fsck.fat', '-n', a if reverse else b],
                           check=True, stdout=subprocess.DEVNULL)
    if actual_a != original or actual_b != target:
        raise RuntimeError(f'{port} {command} wrote unexpected data')
    check_rows(port, command, rows, expected)



def single_drive(port):
    """match the swap sequence and redirected bytes on one unchanged disk."""
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'source.img'
        source = reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img'
        disk.write_bytes(source.read_bytes())
        lines = ['@echo off']
        commands = [('diskcomp', 4), ('diskcomp /1', 3), ('diskcomp /8', 3),
                    ('diskcomp /8/1', 2), ('diskcopy', 6)]
        for i, (command, spaces) in enumerate(commands):
            put(disk, f'IN{i}', b' ' * spaces + b'n')
            lines += [f'{command}<IN{i}>LOG{i}', f'if errorlevel 1 echo failed>ERR{i}']
        lines.append('echo commands complete')
        put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
        files = reference.boot(folder, disk, port)
        for i, (command, spaces) in enumerate(commands):
            copying = command == 'diskcopy'
            first = FIRST.replace(b'FIRST', b'SOURCE') if copying else FIRST
            second = SECOND.replace(b'SECOND', b'TARGET') if copying else SECOND
            output = first + PRESS + status(copying, 1 if '/1' in command else 2,
                                            8 if '/8' in command else 18)
            for step in range(1, spaces):
                output += (second if step % 2 else first) + PRESS
            if copying:
                output += serial((folder / f'{port}.img').read_bytes()) + AGAIN
            else:
                output += OK + COMPARE
            if files.get(f'LOG{i}') != output or files.get(f'ERR{i}'):
                raise RuntimeError(f'{port} {command} returned {files.get(f"LOG{i}")!r}')



def round_trip(port, bits, unit, sectors):
    """check serial input, cancellation and a cold boot of the cloned image."""
    with tempfile.TemporaryDirectory() as work:
        a, b = Path(work) / 'a.img', Path(work) / 'b.img'
        length = 80 * 2 * sectors * 512
        a.write_bytes(bytes(length))
        b.write_bytes(bytes(length))
        subprocess.run(['mkfs.fat', '-F', str(bits), '-s', str(unit), '-g', f'2/{sectors}',
                        '-i', '1234ABCD', a], check=True, stdout=subprocess.DEVNULL)
        put(a, 'CLONED.TXT', b'copied by sector\r\n')
        original = a.read_bytes()
        args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
                '-display', 'none', '-serial', 'stdio', '-monitor', 'none', '-nic', 'none',
                '-no-reboot', '-kernel', ROOT / f'bin/{port}.bin', '-append', 'dos-pio-pair',
                '-drive', f'if=ide,index=0,file={a},format=raw',
                '-drive', f'if=ide,index=2,file={b},format=raw']
        with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
            def send(payload, suffix):
                guest.stdin.write(payload)
                guest.stdin.flush()
                return receive(guest, suffix)

            try:
                receive(guest, b'A>')
                cmd = b'diskcopy a: b:\r'
                if send(cmd, PRESS) != cmd + b'\n' + insert(True):
                    raise RuntimeError(f'{port} failed to prompt before copying')
                send(b'\x03', b'A>')
                if b'\r\ncanceled\r\nA>' not in send(b'if errorlevel 2 echo canceled\r', b'A>'):
                    raise RuntimeError(f'{port} lost Ctrl-C status')
                if b.read_bytes() != bytes(length):
                    raise RuntimeError(f'{port} changed a canceled destination')
                send(cmd, PRESS)
                reply = send(b' ', AGAIN[:-3])
                if reply != status(True, 2, sectors) + FORMAT + serial(b.read_bytes()) + AGAIN[:-3]:
                    raise RuntimeError(f'{port} failed to format and copy, got {reply!r}')
                send(b'n', b'A>')
                if b'copied by sector\r\nA>' not in send(b'type b:\\cloned.txt\r', b'A>'):
                    raise RuntimeError(f'{port} failed to mount the copied secondary volume')
                send(b'diskcomp a: b:\r', PRESS)
                if send(b' ', COMPARE[:-3]) != status(False, 2, sectors) + OK + COMPARE[:-3]:
                    raise RuntimeError(f'{port} compared the serial or reported a mismatch')
                send(b'y', PRESS)
                send(b' ', COMPARE[:-3])
                send(b'n', b'A>')
            finally:
                guest.terminate()
                guest.wait(timeout=5)
        cloned = b.read_bytes()
        if original != a.read_bytes() or original[:39] + original[43:] != cloned[:39] + cloned[43:]:
            raise RuntimeError(f'{port} failed physical copy on FAT{bits}')
        verify(b, 'CLONED.TXT', b'copied by sector\r\n')
        run(b, port, [(b'type cloned.txt', b'copied by sector\r\n')])


def exercise(port):
    single_drive(port)
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        pair(folder, port, 'diskcomp a: b:', insert(False) + status(False) +
             difference(0, 78) + difference(1, 78) + difference(1, 79) + COMPARE)
        pair(folder, port, 'diskcomp /1/8 a: b:', insert(False) + status(False, 1, 8) +
             OK + COMPARE)
        pair(folder, port, 'diskcopy a: b:/1', insert(True) + status(True, 1),
             copy=True, first_side=True)
        pair(folder, port, 'diskcopy a: b:', insert(True) + status(True) + FORMAT,
             copy=True, blank=True)
        pair(folder, port, 'diskcopy b:', insert(True, True) + status(True),
             copy=True, reverse=True)
        if port != 'reference':
            pair(folder, port, 'diskcopy b: a:', insert(True, True) + status(True) +
                 BAD + END + AGAIN, bad_fat=True)
            pair(folder, port, 'diskcopy a: b:', insert(True) + status(True) +
                 BAD + END + AGAIN, short=True)
            pair(folder, port, 'diskcopy a: b:', INVALID, mode='dos-pio')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        reference.utility_cases(Path(work), 'diskette', ERR)
    if reference.REFERENCE.is_file():
        exercise('reference')
    else:
        print('original diskette comparisons skipped because reference.img is absent')
    for variant in reference.PORTS:
        exercise(variant)
        round_trip(variant, 12, 2, 9)
        round_trip(variant, 16, 1, 36)
    print('diskette parser, physical comparisons, copies, side selection and serials passed')
