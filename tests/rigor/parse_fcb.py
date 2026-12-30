"""compare the default psp file names and int 21h function 29h."""

import hashlib
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT

SPECS = (b'', b' ', b'.', b'.bin', b'abc.', b'ab.cd', b'a:one.two', b'b:two.one',
         b'z:*.?', b'?:wild', b'longfilename.extension', b' *.*', b', A:se*.b?n rest',
         b'=\ta:*.xyz', b';,file', b'more!x+next', b'abc/xyz', b'a:\\test',
         b'file.abc.de', b'foo<bar', b'tab\t123', b'[abc]', b'abc*more.txt',
         b'0:123', b'...')


def client():
    # one result records al, the number of characters consumed and the fcb.
    # start each fcb with a distinct drive, name and extension.
    code = bytearray()
    inputs = bytearray()
    records = bytearray()
    for spec in SPECS:
        src = 0x4000 + len(inputs)
        inputs += spec + b'\r'
        for flags in range(16):
            dest = 0x5000 + len(records)
            records += b'..\x01SAVED   EXT1234'
            code += b'\xbe' + struct.pack('<H', src) + b'\xbf' + struct.pack('<H', dest + 2)
            code += bytes((0xb0, flags, 0xb4, 0x29, 0xcd, 0x21, 0xa2)) + struct.pack('<H', dest)
            code += b'\x89\xf0\x2d' + struct.pack('<H', src) + b'\xa2' + struct.pack('<H', dest + 1)
    for address, length in ((0x5c, 32), (0x5000, len(records))):
        code += b'\xba' + struct.pack('<H', address) + b'\xb9' + struct.pack('<H', length)
        code += bytes.fromhex('bb 01 00 b4 40 cd 21')
    code += bytes.fromhex('b8 00 4c cd 21')
    if len(code) > 0x3f00 or len(inputs) > 0x1000 or len(records) > 0xaf00:
        raise ValueError('FCB vector data overlaps another region')
    return code.ljust(0x3f00, b'\0') + inputs.ljust(0x1000, b'\0') + records


def exercise(folder):
    disk = folder / 'source.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    batch = b'@echo off\r\nparse.com abc.txt a:d*.?at>parse.bin\r\necho commands complete\r\n'
    for name, data in [('AUTOEXEC.BAT', batch), ('PARSE.COM', client())]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    expected = None
    for port in (('reference', *reference.PORTS) if compare else reference.PORTS):
        report = reference.boot(folder, disk, port).get('PARSE.BIN', b'')
        if len(report) != 32 + 18 * 16 * len(SPECS):
            raise RuntimeError(f'{port} returned {len(report)} bytes')
        if expected is None:
            # known bytes from the original 4.00 floppy, including the psp.
            digest = '841b2126fc29deaa97919c06ab5601ed37ec5fb94cf633d169852081e4ccc94c'
            if hashlib.sha256(report).hexdigest() != digest:
                raise RuntimeError(f'{port} FCB report changed from the original floppy')
            expected = report
        if report[:32] != expected[:32]:
            raise RuntimeError(f'{port} default FCBs {report[:32]!r}, expected {expected[:32]!r}')
        for i in range(len(SPECS) * 16):
            pos = 32 + i * 18
            got, want = report[pos:pos + 18], expected[pos:pos + 18]
            if got != want:
                raise RuntimeError(f'{port} {SPECS[i // 16]!r} flags {i % 16} gave {got!r}, expected {want!r}')
        print(f'{port} returned {len(SPECS) * 16} parsed FCBs')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
