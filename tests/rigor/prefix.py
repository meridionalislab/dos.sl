"""check dos 4.00 psp copies, register effects and live job tables."""

from io import BytesIO
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from copy_file import LAYOUTS
from images import client_bytes
import reference
from system import put, screen


def check_report(data):
    report = BytesIO(data)

    def word():
        return int.from_bytes(report.read(2), 'little')

    def status(ax, carry):
        saved = report.read(3)
        assert saved == struct.pack('<HB', ax, carry), (report.tell(), saved, ax, carry)

    def read(value):
        assert report.read(1) == value
        status(6 if value == b'\0' else 1, value == b'\0')

    # segment addresses and the shell's saved vectors depend on the loader.
    # start with this run's parent and check every byte except the live
    # ss:sp, which dos updates when a service uses the caller's stack.
    parent = word()
    original = report.read(256)
    handler = word()
    assert original[:2] == b'\xcd\x20'
    assert original[5:10] == bytes.fromhex('9a f0 fe 1d f0')
    assert original[50:54] == struct.pack('<HH', 32, 0)
    assert original[80:84] == bytes.fromhex('cd 21 cb a5')
    assert original[127] == 0xe1 and original[255] == 0xe2

    def snapshot(delta, child=False, closed=False):
        seg = parent + delta
        assert word() == seg
        expected = bytearray(original)
        if child:
            struct.pack_into('<H', expected, 2, seg + 0x123)
            expected[5:10] = bytes.fromhex('9a 30 11 f9 fe')
            struct.pack_into('<H', expected, 22, parent)
        struct.pack_into('<HH', expected, 14, handler, parent)
        expected[29] = 255 if closed else 4
        expected[30] = 255 if child else 5
        expected[43] = 4
        struct.pack_into('<HHHI', expected, 50, 20, 24, seg, 0xffffffff)
        actual = report.read(256)
        assert len(actual) == 256
        for i, value in enumerate(expected):
            if not 46 <= i < 50:
                assert actual[i] == value, (seg, i, actual[i], value)

    status(0x26f0, 1)
    snapshot(0x500)
    status(0x516b, 1)
    assert word() == parent
    status(0x5530, 1)
    snapshot(0x600, child=True)
    status(0x626d, 0)
    assert word() == parent + 0x600
    status(0x26f0, 0)
    snapshot(0x700)
    status(0x516f, 1)
    assert word() == parent + 0x600
    read(b'a')
    read(b'\0')
    status(0x3e04, 0)  # two aliases in each table before the close
    status(0x5070, 1)
    read(b'b')
    read(b'a')
    read(b'\0')
    status(0x5071, 0)
    read(b'c')
    snapshot(0x600, child=True, closed=True)
    status(0x5072, 1)
    status(0x6273, 1)
    assert word() == parent
    read(b'd')
    assert not report.read()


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
    put(disk, 'PREFIX.COM', client_bytes('prefix'))
    put(disk, 'SMALL.EXE', client_bytes('small'))
    put(disk, 'DATA', b'abcd')
    batch = [b'@echo off', b'prefix sample>report.bin', b'if errorlevel 1 echo failed', b'small>mz']
    if layout:
        batch.append(b'prefix W>wrap')
    put(disk, 'AUTOEXEC.BAT', b'\r\n'.join([*batch, b'echo commands complete', b'']))
    for variant in variants:
        tree = reference.boot(folder, disk, variant)
        assert not screen(folder)[2:-2], (variant, screen(folder))
        assert tree['MZ'] == b'Maximum passed\r\n'
        if layout:
            assert tree['WRAP'] == b'wrapped\r\n', (variant, tree['WRAP'])
        check_report(tree['REPORT.BIN'])
        # start a new machine and read the complete binary report back.
        cold = folder / ('cold-' + variant)
        cold.mkdir()
        saved = folder / (variant + '.img')
        put(saved, 'AUTOEXEC.BAT', b'@echo off\r\ncopy /b report.bin again.bin>nul\r\n'
            b'echo commands complete\r\n')
        after = reference.boot(cold, saved, variant)
        assert after['AGAIN.BIN'] == tree['REPORT.BIN'] and after['DATA'] == b'abcd'
    print(variants, 'passed PSP copies, switches, handle inheritance and reboot on',
          layout or 'the original disk')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as name:
        root = Path(name)
        if reference.REFERENCE.is_file():
            exercise(root)
        else:
            print('original PSP comparison skipped because reference.img is absent')
        for index, layout in enumerate(LAYOUTS):
            sub = root / str(index)
            sub.mkdir()
            exercise(sub, layout)
