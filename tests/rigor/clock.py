"""check dos date and time services and the shell against a gregorian calendar"""

import calendar
from datetime import date
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import time

import reference
from images import ROOT, receive, guest_ram

PORTS = ('native', 'assembly')
REPORT = 0xb000


def calendar_cases():
    # visit every february boundary and all twelve month lengths.
    for year in range(1980, 2100):
        for day in (28, 29, 30):
            yield year, 2, day
    for month in range(1, 13):
        last = calendar.monthrange(2000, month)[1]
        for day in (0, 1, last, last + 1):
            yield 2000, month, day
    for year in (0, 1979, 1980, 1999, 2000, 2099, 2100, 65535):
        yield year, 12, 31
        yield year, 1, 1
    for month in (0, 13, 255):
        yield 2004, month, 5
    yield 2000, 2, 29


def client():
    # capture ax, cx, dx and carry before making the next service call.
    program = bytearray(b'\xbf' + struct.pack('<H', REPORT))
    expected = []

    def service(op, cx, dx, result, values=None):
        carry = len(expected) // 2 % 2
        program.extend(b'\xb9' + struct.pack('<H', cx) + b'\xba' + struct.pack('<H', dx))
        program.extend(bytes((0xb8, 0x5a, op, 0xf8 + carry, 0xcd, 0x21)))
        program.extend(bytes.fromhex('ab 89 c8 ab 89 d0 ab 9c 58 25 01 00 ab'))
        response = (cx, dx) if values is None else values
        expected.append(((op, cx, dx), (op * 256 + result, *response, carry)))

    # keep the clock away from midnight during the calendar sweep.
    service(0x2d, 0x0c00, 0, 0)
    current = None
    for year, month, day in calendar_cases():
        try:
            candidate = date(year, month, day)
        except ValueError:
            candidate = None
        valid = candidate is not None and 1980 <= year <= 2099
        if valid:
            current = candidate
        service(0x2b, year, month * 256 + day, 0 if valid else 255)
        service(0x2a, 0, 0, current.isoweekday() % 7, (current.year, current.month * 256 + current.day))

    for h, m, s, c in ((23, 59, 59, 99), (0, 0, 0, 0), (12, 34, 20, 85),
                        (24, 0, 0, 0), (0, 60, 0, 0), (0, 0, 60, 0), (0, 0, 0, 100),
                        (255, 255, 255, 255)):
        valid = h < 24 and m < 60 and s < 60 and c < 100
        service(0x2d, 256 * h + m, 256 * s + c, 0 if valid else 255)
    service(0x2c, 0, 0, 0x5a, (0x0c22, 20 * 256 + 85))
    size = 8 * len(expected)
    program.extend(b'\xba' + struct.pack('<H', REPORT) + b'\xb9' + struct.pack('<H', size))
    program.extend(bytes.fromhex('bb 01 00 b4 40 cd 21 b8 00 4c cd 21'))
    if len(program) + 256 > REPORT or REPORT + size > 0xff00:
        raise ValueError('clock test client exceeds guest segment')
    return program, expected


def services(folder):
    disk = folder / 'clock.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    program, expected = client()
    batch = b'@echo off\r\nclock.com>report.bin\r\necho commands complete\r\n'
    for name, data in [('CLOCK.COM', program), ('AUTOEXEC.BAT', batch)]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    for port in (('reference', *PORTS) if compare else PORTS):
        files = reference.boot(folder, disk, port)
        report = files.get('REPORT.BIN', b'')
        if len(report) != len(expected) * 8:
            raise RuntimeError(f'{port} clock report length {len(report)}')
        for actual, (request, wanted) in zip(struct.iter_unpack('<4H', report), expected, strict=True):
            if request[0] == 0x2c:
                # the reference rounds to timer ticks and returns a different al.
                # compare the documented fields with a one second allowance.
                ax, hm, sc, carry = actual
                elapsed = (sc >> 8) * 100 + (sc & 255) - 2085
                if port == 'reference':
                    valid = (ax >> 8 == 0x2c and (sc & 255) < 100 and -6 <= elapsed <= 100)
                else:
                    valid = ax == wanted[0] and (sc & 255) == 85 and elapsed in (0, 100)
                matches = valid and hm == wanted[1] and carry == wanted[3]
            else:
                matches = actual == wanted
            if not matches:
                raise RuntimeError(f'{port} clock request {request} returned {actual}, expected {wanted}')
    source = 'MS-DOS 4.00 and the calendar' if compare else 'the calendar'
    print(f'both ports passed {len(expected)} clock service calls against {source}')


def shell(port):
    command = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(port),
               '-kernel', ROOT / f'bin/{port}.bin', '-initrd', ROOT / 'bin/disk.img',
               '-rtc', 'base=2001-02-03T04:05:06,clock=vm', '-display', 'none',
               '-serial', 'stdio', '-monitor', 'none', '-nic', 'none', '-no-reboot']
    date_prompt = b'Enter new date (mm-dd-yy): '
    time_prompt = b'Enter new time: '

    def ask(request):
        guest.stdin.write(request if request.endswith(b'\x03') else request + b'\r')
        guest.stdin.flush()
        return receive(guest, b'\r\nA>')

    def check(request, response=b''):
        actual = ask(request)
        expected = request.split(b'\r')[0] + b'\r\n' + response + b'A>'
        if actual != expected:
            raise RuntimeError(f'{port} {request!r} gave {actual!r}, expected {expected!r}')

    def today(display):
        check(b'date\r', b'Current date is ' + display + b'\r\n' + date_prompt + b'\r\n')

    def clock(hour, minute, second, fraction, suffix):
        actual = ask(b'time\r')
        start = f'time\r\nCurrent time is {hour:2}:{minute:02}:'.encode()
        end = f'.{fraction:02}{suffix}\r\n'.encode() + time_prompt + b'\r\nA>'
        field = actual.removeprefix(start).removesuffix(end)
        if len(field) != 2 or not field.isdigit() or not second <= int(field) <= second + 3:
            raise RuntimeError(f'{port} wrong time {actual!r}')

    with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            receive(guest, b'A>')
            today(b'Sat 02-03-01')
            clock(4, 5, 6, 0, 'a')
            check(b'DATE 2/29/00')
            check(b'time 2:03:04.5 p')
            today(b'Tue 02-29-00')
            clock(2, 3, 4, 50, 'p')
            for invalid in (b'2/29/01', b'0/1/99', b'9-31-1984', b'1-1/00', b'1//00',
                            b'1/1/', b'1/1/2100', b'1/1/1979', b'12/31/99x'):
                check(b'date ' + invalid + b'\r', b'Invalid date\r\n' + date_prompt + b'\r\n')
            for invalid in (b'24:00', b'1:60', b'12:30:60', b'12::00', b'1:00.',
                            b'4:6:45.123', b'3:00am', b'0:30p', b'13:10A', b'1:00?'):
                check(b'time ' + invalid + b'\r', b'Invalid time\r\n' + time_prompt + b'\r\n')
            today(b'Tue 02-29-00')
            clock(2, 3, 4, 50, 'p')
            check(b'date 1-1-80')
            today(b'Tue 01-01-80')
            check(b'time 12:45A')
            clock(12, 45, 0, 0, 'a')
            check(b'time 12:00p')
            clock(12, 0, 0, 0, 'p')
            check(b'date 9-31-1984\r2/29/04', b'Invalid date\r\n' + date_prompt + b'2/29/04\r\n')
            today(b'Sun 02-29-04')
            check(b'time 123:44\r1:0\x083:11.09',
                  b'Invalid time\r\n' + time_prompt + b'1:0\x08 \x083:11.09\r\n')
            clock(1, 3, 11, 9, 'a')
            check(b'date\r\x03', b'Current date is Sun 02-29-04\r\n' + date_prompt + b'\r\n')
            check(b'time 23:59:59.85')
            time.sleep(1.1)
            # native samples the clock when it displays each prompt.
            check(b'')
            today(b'Mon 03-01-04')
            clock(12, 0, 0, 85, 'a')
            guest.stdin.write(b'prompt $D $T$N$G\r')
            guest.stdin.flush()
            shown = receive(guest, b'A>')
            if b'Mon 03-01-04 12:00:' not in shown or b'.85a' not in shown:
                raise RuntimeError(f'{port} failed the clock prompt {shown!r}')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    print(f'{port} passed date and time commands, retries and leap day rollover')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='clock-') as name:
        services(Path(name))
    for variant in PORTS:
        shell(variant)
