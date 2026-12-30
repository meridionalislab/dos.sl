"""exercise dos services and the real-mode loader on disposable volumes."""

from itertools import product
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from copy_file import LAYOUTS
from images import client_bytes, guest_ram
import reference
from system import put, screen


def words(*items):
    return struct.pack('<' + 'H' * len(items), *items)


def dpb(mask, shift, reserved, entries, first, last, size, directory, media):
    # the us setdpb entry leaves the drive, unit, driver, access and
    # chain fields untouched. the non-fat branch writes even less.
    result = bytearray(b'\xa5' * 33)
    result[2:4] = words(512)
    result[8] = 2 if size else 0
    if size:
        result[4:8] = bytes([mask, shift]) + words(reserved)
        result[9:19] = words(entries, first, last, size, directory)
        result[23] = media
    result[13:15] = words(last)
    result[29:] = words(0, 0xffff)
    return result + words(0x5300 | (last & 255)) + b'\1'


def services():
    def status(ax, carry=1):
        return words(ax) + bytes([carry])

    # the first character and the buffered line are echoed to stdout.
    return (b'aefg\r' + b' ' * 15 + b'\0' + status(0, 0) + words(0)
            + b''.join(status(op << 8) for op in (0x18, 0x1d, 0x1e, 0x20, 0x61))
            + status(0x680d, 0) + status(0x6888, 0)
            + status(0x0341) + status(0x045a) + status(0x6805, 0) * 2
            + status(6) * 2 + status(0, 0)
            + dpb(0, 0, 1, 224, 33, 2848, 9, 19, 0xf0)
            + dpb(0, 0, 1, 512, 97, 8096, 32, 65, 0xf8)
            + dpb(3, 2, 3, 512, 435, 42392, 200, 403, 0xf8)
            + dpb(0, 0, 0, 0, 0, 513, 0, 0, 0)
            + words(24, 0)
            + words(0x1900, 0x998, 0x3064, 0x3099, 0x1999, 0, 0x5236, 0, 0, 0, 0, 0x41)
            + status(0x0c00) * 2
            + b''.join(status(0x0c00 | c) for c in b'abcd\r')
            + words(0x0c00, 0x40) + b'\x0a\x03efg\r' + words(0x1900, 0))


def conditions():
    result = bytearray()
    for overflow, sign, zero, parity, carry in product((False, True), repeat=5):
        less = sign != overflow
        for flag in (overflow, carry, zero, carry or zero, sign, parity, less, less or zero):
            result.extend((flag, flag, not flag, not flag))
    return result


def hardware(report):
    def bcd(byte):
        assert byte % 16 < 10 and byte // 16 < 10
        return byte // 16 * 10 + byte % 16

    def pair(word):
        return bcd(word >> 8), bcd(word & 255)

    values = struct.unpack('<29H', report)
    assert values[:8] == (0x4227, 1, 0, 0, 639, 1, 0, 0), values
    assert values[8:10] == (0, 0) and (values[10] << 16 | values[11]) < 1573040
    for i in (12, 16):
        assert values[i] == values[i+2] >> 8 and values[i+1] == 0
    hour, minute = pair(values[14])
    second, daylight = pair(values[15])
    assert hour < 24 and minute < 60 and second < 60 and daylight == 0
    century, year = pair(values[18])
    month, day = pair(values[19])
    assert century in (19, 20) and year <= 99 and 1 <= month <= 12 and 1 <= day <= 31
    assert values[20:22] == (0xfc00, 0)
    assert values[24:] == (0, 0, 0, 0, 0x9fc0)


def overlay(offset):
    # the caller sets the relocation factor one paragraph below the
    # load address. dos adds it to the fixup segment as well as the word.
    return (words(0x5a4d, 0, 1, 1, 2, 0, 1, 0, 0, 0, 0, 0, 28, 0, offset, 1)
            + b'xy' + words(0x401) + bytes(476))


def resident_memory(tree):
    def largest(report):
        marker = b' largest executable program size'
        return int(report.split(marker, 1)[0].splitlines()[-1])

    before, during, after = (tree[name + '.MEM'] for name in ('BEFORE', 'DURING', 'AFTER'))
    assert before == after
    assert during.count(b'      Resident ') == before.count(b'      Resident ') + 1
    # the hook keeps 32 paragraphs and splitting off a free mcb costs one.
    assert largest(before) - largest(during) == 33 * 16


def exercise(folder, layout=None):
    disk = folder / 'source.img'
    variants = reference.PORTS
    if layout:
        bits, sectors, kib = layout
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                        disk, str(kib)], check=True)
    else:
        shutil.copyfile(reference.REFERENCE, disk)
        variants = ('reference', *variants)
    for name in ('compat', 'loadonly', 'launch', 'borrow', 'extended', 'hardware', 'portio', 'chain'):
        put(disk, name.upper() + '.COM', client_bytes(name))
    put(disk, 'TSR.COM', client_bytes('resident'))
    put(disk, 'DATA.COM', b'\xcd\x20' + bytes(96))
    put(disk, 'BIG.EXE', client_bytes('large'))
    put(disk, 'AUXDATA.TXT', b'ABC')
    put(disk, 'IN.TXT', b'abcdefg\r')
    put(disk, 'FLAT.OVL', b'ABCD' + bytes(508))
    put(disk, 'MZ.OVL', overlay(2))
    put(disk, 'BAD.OVL', overlay(479))
    commands = [
        '@echo off', 'compat<in.txt>do.out',
        'compat Q>name.out', 'borrow>table.out', 'portio>uart.out', 'extended>cpu.out',
        'hardware>bios.out', 'echo ok', 'loadonly>load.out', 'loadonly M>loadmz.out', 'big.exe',
        'if errorlevel 24 echo wrong', 'if not errorlevel 23 echo wrong',
        ('launch T' if layout else 'launch') + '>first.out', 'if errorlevel 1 echo failed',
        'tsr J', 'tsr Q>second.out',
        *(['mem /program>before.mem'] if layout else []),
        'chain I', 'if errorlevel 6 echo wrong', 'if not errorlevel 5 echo wrong',
        *(['mem /program>during.mem'] if layout else []),
        'chain Q>hook.out', 'tsr Q>third.out', 'chain Q>again.out',
        'chain U', 'if errorlevel 1 echo failed', 'tsr Q>fourth.out',
        *(['mem /program>after.mem'] if layout else []),
        *(['extended overlong'] if layout else []),
        'echo commands complete', '',
    ]
    put(disk, 'AUTOEXEC.BAT', '\r\n'.join(commands).encode())
    expected = {
        'AUXDATA.TXT': b'AZC', 'DO.OUT': services(),
        'NAME.OUT': b'TEST NAME      \0' + bytes(3) + words(0x1234),
        'TABLE.OUT': b'a' + words(1) + b'\0' + words(6) + b'b' + words(1),
        'UART.OUT': b'\x9a\x9aX\x03Y\x04Y',
        'CPU.OUT': words(0x85, 0xff85, 1, 15129, 0x101, 4, 13, 1, 0x101,
                         0x8002, 0x4002, 0x15, 0x800a, 0x4002, 0x4002, 0x4002, 3) + conditions(),
        'FIRST.OUT': (words(0) + b'ABCD' + words(0) + b'xy' + words(0x401)
                      + (words(11) + b'xy' + words(0x401) if layout else b'')
                      + words(23, 0x307, 0, 0x101)),
        'SECOND.OUT': words(0x102, 0x201), 'THIRD.OUT': words(0x103, 0x202),
        'HOOK.OUT': words(0x715a, 4) + b'a', 'AGAIN.OUT': words(0x715a, 4) + b'b',
        'FOURTH.OUT': words(0x104, 0x203),
    }
    console = [b'Xok']
    if layout:
        console.append(b'Invalid program format')
    for variant in variants:
        tree = reference.boot(folder, disk, variant, reference_ram=guest_ram('native'))
        assert screen(folder)[2:-2] == console, (variant, screen(folder))
        files = {name: tree[name] for name in expected if name in tree}
        if failures := list(reference.differences(variant, expected, files)):
            raise RuntimeError('\n'.join(failures))
        hardware(tree['BIOS.OUT'])
        if layout:
            resident_memory(tree)
        # only the absolute segment of the child depends on the system.
        for name, entry, stack, ss, cs, code in (
                ('LOAD.OUT', 0x100, 0xfffc, 0, 0, 0),
                ('LOADMZ.OUT', 0, 0x3fe, 0x10, 0x1010, 23)):
            load = struct.unpack('<15H', tree[name])
            assert load[2] > 0x1000 and load[:2] + load[3:] == (
                entry, 0x700, stack, ss, entry, cs, 0, 0, 0, 0, 0, 0, 128, code), load
        cold = folder / ('cold-' + variant)
        cold.mkdir()
        saved = folder / (variant + '.img')
        put(saved, 'AUTOEXEC.BAT', b'@echo off\r\ncopy /b auxdata.txt again.bin>nul\r\n'
            b'echo commands complete\r\n')
        after = reference.boot(cold, saved, variant, reference_ram=guest_ram('native'))
        assert after['AGAIN.BIN'] == b'AZC'
        assert all(after.get(name) == data for name, data in expected.items())
        print(variant, 'passed services, CPU, BIOS, EXEC, resident chains and reboot on',
              layout or 'the original disk')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as name:
        root = Path(name)
        if reference.REFERENCE.is_file():
            exercise(root)
        else:
            print('original execution comparison skipped because reference.img is absent')
        for index, layout in enumerate(LAYOUTS):
            sub = root / str(index)
            sub.mkdir()
            exercise(sub, layout)
