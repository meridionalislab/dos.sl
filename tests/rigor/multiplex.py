"""check every graftabl multiplex request before and after installation"""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from images import ROOT, boot

BASE = {'native': 0x800000, 'assembly': 0x600000}
MAILBOX = 0x2000
RECORD = struct.Struct('<HHHHH')
WRAPS = ((0x3500, 0xfffd), (0x5000, 0xfffe), (0x7000, 0xffff), (0xffff, 15))


def client():
    code = bytearray()
    for op in range(256):
        # set bx to a unique mailbox and alternate carry on each call
        bx = MAILBOX + op * RECORD.size
        code.extend(struct.pack('<BHBHB', 0xbb, bx, 0xb8, 0xb000 + op, 0xf8 + (op & 1)))
        # save ax flags and bx in the last three words of the record
        code.extend(bytes.fromhex('cd 2f 89 47 04 9c 5a 89 57 06 89 5f 08'))
    for segment, offset in WRAPS:
        # seed the mailbox through aliases with small offsets
        for word in (offset, (offset + 2) & 0xffff):
            for byte in range(2):
                address = (segment * 16 + word + byte) & 0xfffff
                code.extend(struct.pack('<BH', 0xb8, address >> 4))
                code.extend(bytes.fromhex('8e d8 c6 06') + bytes([address & 15, 0, 0xa5]))
        code.extend(struct.pack('<BH', 0xb8, segment))
        code.extend(bytes.fromhex('8e d8 bb') + struct.pack('<H', offset))
        code.extend(bytes.fromhex('b8 01 b0 cd 2f'))
    code.extend(bytes.fromhex('cd 20'))
    if len(code) > MAILBOX - 0x100:
        raise RuntimeError('client overlaps the mailboxes')
    return code.ljust(MAILBOX - 0x100, b'\0') + b'\xa5' * (RECORD.size * 256)


def check(folder, variant, installed):
    disk = folder / 'volume.img'
    shutil.copyfile(ROOT / 'bin/disk.img', disk)
    files = {'AUTOEXEC.BAT': b'@echo Startup\r\n', 'REQUEST.COM': client()}
    for name, body in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=body, check=True)
    cases = []
    if installed:
        cases.append((b'graftabl', b'Previous Code Page: None\r\nActive Code Page: 437\r\n'))
    cases.append((b'request', b''))
    boot(folder, disk, cases, variant)
    with (folder / 'ram').open('rb') as guest:
        guest.seek(BASE[variant])
        memory = guest.read(0x100000)
        if not installed:
            guest.seek(0x7c)
            vector = guest.read(4)
            off, seg = struct.unpack('<HH', vector)
            address = 16 * seg + off
            if 0xc0000 <= address and address + 1024 <= 0xd0000:
                guest.seek(address)
                if memory[address:address + 1024] != guest.read(1024):
                    raise RuntimeError(f'{variant} different firmware scanlines')
            else:
                vector = bytes(4)
            if memory[0x7c:0x80] != vector:
                raise RuntimeError(f'{variant} unexpected firmware graphics pointer')
    for op in range(256):
        offset = MAILBOX + op * RECORD.size
        off, seg, ax, flags, bx = RECORD.unpack_from(memory, 0x10000 + offset)
        expected = 0xb0ff if installed and op < 0xf8 else 0xb000 + op
        target = (0, 0x200) if installed and op == 1 else (0xa5a5, 0xa5a5)
        if (off, seg) != target or ax != expected or flags & 1 != op & 1 or bx != offset:
            raise RuntimeError(f'{variant} installed={installed} request {op:#x} returned '
                               f'{off=:04x} {seg=:04x} {ax=:04x} {flags=:04x} {bx=:04x}')
    for segment, offset in WRAPS:
        result = bytes(memory[(segment * 16 + word + byte) & 0xfffff]
                       for word in (offset, (offset + 2) & 0xffff) for byte in range(2))
        if result != (bytes.fromhex('00 00 00 02') if installed else b'\xa5' * 4):
            raise RuntimeError(f'{variant} {segment:04x}:{offset:04x} returned {result!r}')
    print(f'{variant} passed 256 requests and {len(WRAPS)} boundary cases with installed={installed}')


if __name__ == '__main__':
    for variant in BASE:
        for installed in (False, True):
            with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='graftabl-') as name:
                check(Path(name), variant, installed)
