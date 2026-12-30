"""compare string transfers and register effects against a real processor under dos"""

import itertools
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from images import ROOT, client_bytes

# each record contains ax cx si di flags and a guarded destination
SOURCE = 0x8100
RECORD = 0x8200
LEFT = bytes.fromhex('44 33 55 66 77 88 99 aa ff ff 11 22 33 44 00 80')
RIGHT = bytes.fromhex('44 33 55 66 77 88 99 aa 00 00 44 33 99 aa 00 80')
SIZE = len(RIGHT) + 10
CASES = list(itertools.product((0xa4, 0xa5, 0xa6, 0xa7, 0xaa, 0xab, 0xac, 0xad, 0xae, 0xaf),
                               (None, 0xf2, 0xf3), (False, True), (0, 1, 7)))


def word(value):
    return struct.pack('<H', value & 65535)


def expected(op, prefix, reverse, count, record):
    size = 1 + (op & 1)
    step = -size if reverse else size
    src = dst = 16 - size if reverse else 0
    data = bytearray(RIGHT)
    ax = 0x3344
    flags = 0x44
    kind = op & 0xfe
    mask = (1 << (size * 8)) - 1
    sign = (mask + 1) // 2
    for _ in range(count if prefix else 1):
        a = int.from_bytes(LEFT[src:src + size], 'little')
        b = int.from_bytes(data[dst:dst + size], 'little')
        if kind in (0xaa, 0xae):
            a = ax & mask
        if kind in (0xa4, 0xaa):
            data[dst:dst + size] = a.to_bytes(size, 'little')
        if kind == 0xac:
            ax = ax & ~mask | a
        if kind in (0xa6, 0xae):
            diff = (a - b) & mask
            flags = int(a < b) | (4 if (diff & 255).bit_count() % 2 == 0 else 0)
            flags |= (a ^ b ^ diff) & 16
            flags |= (64 if diff == 0 else 0) | (128 if diff & sign else 0)
            if (a ^ b) & (a ^ diff) & sign:
                flags |= 2048
        if kind not in (0xaa, 0xae):
            src += step
        if kind != 0xac:
            dst += step
        if prefix:
            count -= 1
            if kind in (0xa6, 0xae) and (prefix == 0xf3) != (a == b):
                break
    return (word(ax) + word(count) + word(SOURCE + src) + word(record + 10 + dst)
            + word(flags | (1024 if reverse else 0)) + data)


def client():
    # fixed immediate and direct register forms keep each instruction independent
    program = bytearray()
    inputs = bytearray()
    output = bytearray()
    for case in CASES:
        op, prefix, reverse, count = case
        record = RECORD + len(inputs)
        offset = 15 - (op & 1) if reverse else 0
        inputs += bytes(10) + RIGHT
        program += b'\xbe' + word(SOURCE + offset) + b'\xbf' + word(record + 10 + offset)
        program += b'\xb9' + word(count) + b'\xb8' + word(0x3344)
        program += bytes([0xfd if reverse else 0xfc, 0x39, 0xc0])
        if prefix:
            program.append(prefix)
        program.append(op)
        # capture flags before clearing direction and ignore reserved bits
        program += bytes.fromhex('9c 5a fc 81 e2 d5 0c a3') + word(record)
        for reg, delta in [(1, 2), (6, 4), (7, 6), (2, 8)]:
            program += bytes([0x89, 6 + 8 * reg]) + word(record + delta)
        output += expected(*case, record)
    program += b'\xba' + word(RECORD) + b'\xb9' + word(len(output))
    program += bytes.fromhex('bb 01 00 b4 40 cd 21 b8 00 4c cd 21')
    if len(program) > SOURCE - 256 or RECORD + len(inputs) > 0xff00:
        raise ValueError('client exceeds guest segment')
    payload = (program.ljust(SOURCE - 256, b'\0') + LEFT).ljust(RECORD - 256, b'\0')
    return payload + inputs, output


def exercise(folder):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    program, records = client()
    batch = (b'@echo off\r\nstrings>result.bin\r\npointers>far.out\r\n'
             b'if errorlevel 1 echo failed>>far.out\r\necho commands complete\r\n')
    for name, data in [('STRINGS.COM', program), ('POINTERS.COM', client_bytes('pointers')),
                       ('AUTOEXEC.BAT', batch)]:
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    for variant in (('reference',) if compare else ()) + ('native', 'assembly'):
        files = reference.boot(folder, disk, variant)
        if files.get('FAR.OUT') != b'match\r\n':
            raise RuntimeError(f'{variant} unexpected far transfer report {files.get("FAR.OUT")!r}')
        actual = files.get('RESULT.BIN', b'')
        if len(actual) != len(records):
            raise RuntimeError(f'{variant} unexpected result size {len(actual)}')
        for index, case in enumerate(CASES):
            pos = slice(index * SIZE, index * SIZE + SIZE)
            if actual[pos] != records[pos]:
                raise RuntimeError(f'{variant} {case} expected {records[pos].hex()} got {actual[pos].hex()}')
        print(f'{variant} passed {len(CASES)} string instruction cases and far transfers')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
