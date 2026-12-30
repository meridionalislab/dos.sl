"""exercise the dos 4.00 smartaar interface and a disposable fixed volume."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import fdisk
import images
import persist
import reference
from dos_services import client
from fastopen import fixed_disk
from join import fresh, put

DRIVER = images.ROOT / 'bin/reference/SMARTDRV.SYS'
ORIGINAL = DRIVER.is_file() and reference.REFERENCE.is_file()
VARIANTS = ('reference', *reference.PORTS) if ORIGINAL else reference.PORTS
TITLE = 'Microsoft SMARTDrive Disk Cache v2.10'
MISSING = 'No hard drives on system'
EMS = 'Expanded Memory Manager not present'
BAD = 'Invalid parameter'
# cylinder 3, head 2, sector 1. leave both fats and the root directory alone.
START = 3150 * 512
OLD = b'MSD4TEST' + bytes([0xa5]) * 504
NEW = b'CACHE_OK' + bytes([0x5a]) * 504
PAYLOAD = b'File_OK!' + bytes(504)
PAD = b'\xcc'


def result(ax):
    return struct.pack('<HH', abs(ax), 65535 if ax < 0 else 0)


# handle, device flags, status, denied ordinary i/o, linked device header
# and a short ioctl read with its untouched destination.
HEADER = (result(5) + result(0xc8c0) + struct.pack('<H', 0xc8c0) + result(255)
          + result(511) + result(-5) * 2 + struct.pack('<H8s', 0xc800, b'SMARTAAR')
          + result(0) + PAD * 40)


def packets(kb, drive, exercise):
    """return requests and byte-exact results, including the 40-byte status."""
    request = bytearray()
    reply = bytearray(HEADER)
    flags = [0, 0, 1, 0, 1092, 0, 0, 1, 0]
    tracks = kb * 2 // 63
    used = locked = 0

    def send(op, count=1, lo=0, hi=0, ax=None):
        request.extend((op, count, lo, hi))
        reply.extend(result(count if ax is None else ax))
        reply.extend(result(40))
        # the emitted windows build keeps the four hit/total counters
        # and the dirty count zero. ems page counts are also zero here.
        reply.extend(struct.pack('<4BH4B4L7H', *flags, 0, 0, 0, 0,
                                 tracks, used, locked, 0, 0, 0, 0))
        reply.extend(PAD * 8)

    send(1)                             # flush and invalidate
    if exercise == 'raw':
        used = 1
        send(0x82, 1, 2, 1)
        send(0x83, 1, 2, 1)
        send(0x82, 1, 2, 1)            # cached despite pending read fault
        used = 0
        send(1)                         # invalidation forces physical i/o
        send(0x82, 1, 2, 1, ax=-0x2000)
        used = 1
        send(0x82, 1, 2, 1)
        return request, reply + NEW
    if exercise == 'fault':
        used = 1
        send(0x82, 1, 2, 1)
        send(0x83, 1, 2, 1)
        send(1, ax=-29)                # retain the track after failed flush
        used = 0
        send(1)
        return request, reply
    if exercise == 'read':
        used = 1
        send(0x82, 1, 2, 1)
        return request, reply + NEW
    if exercise == 'file':
        used = 2                       # fat plus file data
        send(0x91, 1, drive, ax=512)
        return request, reply + PAYLOAD
    if exercise == 'bounds':
        send(0x82, 1, 16, 1, ax=-0x400)
        send(0x82, 0, 2, 1, ax=-0x400)
        send(0x82, 1, 2, 0, ax=-0x400)
        return request, reply
    if exercise != 'write':
        return request, reply

    # miss, a second sector in the same track, a locked track, a
    # transfer crossing into another head, then a full-cache miss.
    used = 1
    send(0x82, 1, 3, 1)
    send(0x82, 1, 3, 2)
    flags[5] = locked = 1
    send(6, 3)
    used = 3
    send(0x82, 4, 4, 62)
    used = 4
    send(0x82, 1, 7, 1)
    send(0x82, 1, 8, 1)
    locked = 4
    send(6, 0)
    send(0x82, 1, 9, 1)
    flags[5] = locked = 0
    send(7)
    send(0)
    flags[2] = used = 0
    send(2, 0)
    send(0x82, 1, 6, 1)
    flags[2] = 1
    send(3)
    send(0x84, 1, 6, 1)
    send(4, 1, 3, ax=0)
    send(4, 2, 4, ax=0)
    flags[0] = 1
    send(4, 2, 1)
    flags[1] = 1
    send(4, 2, 3)
    send(5, 2, 10, ax=0)
    flags[4] = 0x1234
    send(5, 3, 0x34, 0x12)
    send(8, 1, 1, ax=0)
    flags[6] = 1
    send(8, 2, 1)
    send(9)
    send(10, 2, 2, ax=0)
    flags[7] = 0
    send(10, 2, 0)
    send(11, 0, ax=-5)
    send(12, 3, 1, ax=-5)
    send(13, 1, ax=-5)
    used = 1
    send(0x82, 1, 2, 1)
    send(0x83, 1, 2, 1)
    send(0x82, 1, 2, 1)
    used = 0
    send(1)
    used = 1
    send(0x90, 1, drive, ax=0)        # dos absolute read of the bios write
    return request, reply + NEW


def check_output(folder, variant, args, expected):
    cells = (folder / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip().decode('cp437') for i in range(0, 2000, 80)]
    if isinstance(expected, str):
        wanted = [TITLE, 'SMARTDrive : ' + expected]
    else:
        wanted = [TITLE, f'    Cache size: {expected}K in Extended Memory',
                  f'    Room for {expected * 2 // 63} tracks of 63 sectors each']
    actual = [r for r in rows if 'SMARTDrive' in r or 'Cache size:' in r or 'Room for' in r]
    if actual != wanted:
        raise RuntimeError(f'{variant} {args!r} boot messages {actual!r}, expected {wanted!r}')


def boot(folder, variant, args, expected, exercise='', prior=None, primary=False):
    disk = folder / 'input.img'
    second = fixed = target = None
    if variant == 'reference':
        shutil.copyfile(reference.REFERENCE, disk)
        put(disk, 'SMARTDRV.SYS', DRIVER.read_bytes())
        if expected != MISSING:
            fixed = target = fixed_disk(folder)
        drive = 2
    else:
        if not primary:
            fresh(disk)
        if expected != MISSING:
            target = disk if primary else folder / 'second.img'
            if not primary:
                second = target
            subprocess.run(['mkfs.fat', '--invariant', '-g', '16/63', '-F', '16', '-s', '1',
                            '-C', target, '2400'], check=True, stdout=subprocess.DEVNULL)
        drive = 0 if primary else 1

    if prior:
        shutil.copyfile(prior, target)
    elif target:
        volume = f'{target}@@{63 * 512}' if fixed else target
        put(volume, 'LINES.BIN', PAYLOAD)
        with target.open('r+b') as out:
            out.seek(START)
            out.write(OLD)
    put(disk, 'CONFIG.SYS', f'Device=A:\\Smartdrv.Sys {args}\r\n'.encode())
    put(disk, 'AUTOEXEC.BAT', b'@echo off\r\ncheck>result.dat\r\necho commands complete\r\n')
    request, reply = (b'', result(-2)) if isinstance(expected, str) else packets(expected, drive, exercise)
    report_data = int(exercise in ('write', 'read', 'file'))
    code = client(folder, 'smartdrv')
    put(disk, 'CHECK.COM', code[:-2] + bytes([report_data]) + request + b'\xff')
    original = target.read_bytes() if target else b''
    output = reference.boot(folder, disk, variant, fixed, secondary=second)
    check_output(folder, variant, args, expected)
    if variant != 'reference' and 'SMARTDRV.SYS' in output:
        raise RuntimeError(f'{variant} unexpectedly loaded the binary')
    actual = output.get('RESULT.DAT', b'')
    if actual != reply:
        off = next((i for i, (a, b) in enumerate(zip(actual, reply)) if a != b),
                   min(len(actual), len(reply)))
        raise RuntimeError(f'{variant} {args!r} {exercise} at {off}, got {actual[off:off+16].hex()} '
                           f'expected {reply[off:off+16].hex()}')
    if target:
        saved = fixed or (folder / (variant + ('.img' if primary else '-b.img')))
        after = saved.read_bytes()
        if exercise == 'write':
            original = original[:START] + NEW + original[START+512:]
        if not primary and after != original:
            raise RuntimeError(f'{variant} unexpected fixed disk changes')
        if primary and after[START:START+512] != original[START:START+512]:
            raise RuntimeError(f'{variant} changed the protected sector')
        if second:
            subprocess.run(['fsck.fat', '-n', saved], check=True, stdout=subprocess.DEVNULL)
        return saved


def cache_hit(folder, variant):
    # inject a read error after the first write to the fixed disk. the
    # read following the write must hit. the same read after invalidation
    # must reach the controller and see the error exactly once.
    disk = fresh(folder / 'boot.img')
    fixed = fdisk.blank(folder, 4)
    fdisk.raw(fixed, START // 512, OLD)
    before = fixed.read_bytes()
    put(disk, 'CONFIG.SYS', b'Device=SMARTDRV.SYS 128\r\n')
    request, reply = packets(128, 0, 'raw')
    put(disk, 'CHECK.COM', client(folder, 'smartdrv')[:-2] + b'\1' + request + b'\xff')
    fault = folder / 'read.conf'
    fault.write_text('[set-state]\nevent = "write_aio"\nnew_state = "2"\n'
                     '[inject-error]\nevent = "read_aio"\nstate = "2"\nsector = "3150"\n'
                     'errno = "5"\nonce = "on"\n')
    path = f'blkdebug:{fault}:{fixed},rerror=report'
    args = fdisk.machine(variant, disk, path, serial=True)
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as guest:
        try:
            images.receive(guest, b'A>')
            guest.stdin.write(b'check>result.dat\r')
            guest.stdin.flush()
            images.receive(guest, b'\r\nA>')
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    persist.verify(disk, 'RESULT.DAT', reply)
    if fixed.read_bytes() != before[:START] + NEW + before[START+512:]:
        raise RuntimeError(f'{variant} unexpected raw sector change')


def failed_flush(folder, variant):
    disk = fresh(folder / 'fixed.img', 16, 2400)
    put(disk, 'CONFIG.SYS', b'Device=SMARTDRV.SYS 128\r\n')
    with disk.open('r+b') as out:
        out.seek(START)
        out.write(OLD)
    request, reply = packets(128, 0, 'fault')
    put(disk, 'CHECK.COM', client(folder, 'smartdrv')[:-2] + b'\0' + request + b'\xff')
    fault = folder / 'fault.conf'
    fault.write_text('[inject-error]\nevent = "write_aio"\nsector = "3150"\nerrno = "5"\nonce = "on"\n')
    persist.run(f'blkdebug:{fault}:{disk},werror=report', variant,
                [(b'check>result.dat', b'E3\r\n')])
    persist.verify(disk, 'RESULT.DAT', reply)
    if disk.read_bytes()[START:START+512] != NEW:
        raise RuntimeError(f'{variant} skipped retrying the pending write')


def check(variant):
    for args, expected in (('', MISSING), ('', 256), ('8192', 8192), ('65664', 128),
                           ('127', BAD), ('8193', BAD), ('256,512', BAD), ('/E', BAD),
                           ('/a /A', BAD), ('128 /a', EMS)):
        with tempfile.TemporaryDirectory() as work:
            boot(Path(work), variant, args, expected)
    with tempfile.TemporaryDirectory() as old, tempfile.TemporaryDirectory() as new:
        saved = boot(Path(old), variant, '128', 128, 'write')
        boot(Path(new), variant, '128', 128, 'read', prior=saved)
    with tempfile.TemporaryDirectory() as work:
        boot(Path(work), variant, '128', 128, 'file')
    if variant != 'reference':
        with tempfile.TemporaryDirectory() as work:
            boot(Path(work), variant, '128', 128, 'bounds', primary=True)
        with tempfile.TemporaryDirectory() as work:
            failed_flush(Path(work), variant)
        with tempfile.TemporaryDirectory() as work:
            cache_hit(Path(work), variant)
    print(f'{variant} passed SMARTDrive options, SMARTAAR controls, FAT and raw sectors across a reboot')


if __name__ == '__main__':
    if not ORIGINAL:
        print('original SMARTDRV.SYS unavailable, skipping its boot comparisons')
    for system in VARIANTS:
        check(system)
