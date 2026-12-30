"""run nasm integer programs under both ports and optionally original dos."""

from itertools import product
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from cpu import szp
from images import ROOT

# capture all operand registers, a guarded memory word and the defined flags.
RECORD = struct.Struct('<6H')
STATUS = 0x8d5
INITIAL = dict(ax=0x65a5, bx=0x48cb, cx=0x3355, dx=0x5a5a, cell=0x96ed, flags=STATUS)


def vector(op, before, changes, mask=STATUS):
    start = INITIAL | before
    return op, start, start | changes, mask


def signed(value, width):
    sign = 1 << (width - 1)
    return (value ^ sign) - sign


def shifts(large):
    # the 8086 consumes all eight count bits. the qemu reference cpu masks
    # counts to five bits, so test the longest counts against the model only.
    for width, op, cf in product((8, 16), ('rol', 'ror', 'rcl', 'rcr', 'shl', 'shr', 'sar'), (0, 1)):
        high = 1 << (width - 1)
        mask = high * 2 - 1
        counts = (32, 255) if large else (0, 1, 2, width - 1, width, width + 1)
        for value, count in product((0, 1, high + 3, mask), counts):
            source = (0x4a00 if width == 8 else 0) | value
            old = (STATUS & ~1) | cf
            if count == 0:
                result, flags, checked = value, old, STATUS
            elif op.startswith('r'):
                ring = width + (op in ('rcl', 'rcr'))
                packed = value | ((cf << width) if ring > width else 0)
                offset = (count if op.endswith('l') else -count) % ring
                rotated = ((packed << offset) | (packed >> (ring - offset))) % (1 << ring)
                result = rotated & mask
                carry = rotated >> width if ring > width else int(bool(result & (1 if op == 'rol' else high)))
                flags, checked = (old & 0xd4) | carry, 0xd5
            else:
                x = signed(value, width) if op == 'sar' else value
                result = (x << count if op == 'shl' else x >> count) & mask
                carry = ((x << count) >> width if op == 'shl' else x >> (count - 1)) & 1
                flags = szp(result, width) | carry
                checked = 0xc5 if count < width or large else 0xc4
            if count == 1:
                flags |= 2048 * bool((value ^ result) & high)
                checked |= 2048
            operand = 'ax' if width == 16 else 'al'
            yield vector(f'{op} {operand},cl', dict(ax=source, cx=count, flags=old),
                         dict(ax=(source & ~mask) | result, flags=flags), checked)
            if not large and count in (1, 2):
                size = 'word' if width == 16 else 'byte'
                yield vector(f'{op} {size} [cs:cell],{count}', dict(cell=source, flags=old),
                             dict(cell=(source & ~mask) | result, flags=flags), checked)


def arithmetic():
    for width in (8, 16):
        limit = 1 << width
        mask = limit - 1
        high = limit // 2
        reg = 'bh' if width == 8 else 'bx'
        size = 'byte' if width == 8 else 'word'
        edges = (0, 1, 15, high - 1, high, mask)
        for x in edges:
            word = (x << 8) | 0x33 if width == 8 else x
            for op, value in (('inc', x + 1), ('dec', x - 1), ('not', ~x), ('neg', -x)):
                value &= mask
                result = (value << 8) | 0x33 if width == 8 else value
                overflow = (x == high - 1 if op == 'inc' else x == high)
                flags = szp(value, width) | (2048 * overflow) | (1 if op != 'neg' else int(x != 0))
                aux = (x % 16 == 15 if op == 'inc' else x % 16 == 0 if op == 'dec' else x % 16 != 0)
                flags |= 16 * aux
                yield vector(f'{op} {reg}', dict(bx=word),
                             dict(bx=result, flags=STATUS if op == 'not' else flags))
            yield vector(f'test {size} [cell],0x81', dict(cell=x),
                         dict(flags=szp(x & 0x81, width)), 0x8c5)
        for x, y, is_signed in product(edges, edges, (False, True)):
            a, b = (signed(x, width), signed(y, width)) if is_signed else (x, y)
            lo = -high if is_signed else 0
            value = a * b
            expected = dict(ax=value & 65535, flags=0x801 * (not lo <= value < lo + limit))
            if width == 16:
                expected['dx'] = value >> 16 & 65535
            yield vector(f'{"imul" if is_signed else "mul"} {size} [cell]',
                         dict(ax=x, cell=y), expected, 0x801)
            if not b:
                continue
            # construct a double-width dividend with a known quotient.
            remainder = (abs(b) - 1) * (-1 if a * b < 0 else 1)
            dividend = a * b + remainder
            before = dict(ax=dividend & 65535, bx=(y << 8 if width == 8 else y))
            after = dict(ax=x)
            if width == 16:
                before['dx'] = dividend >> 16 & 65535
                after['dx'] = remainder & mask
            else:
                after['ax'] |= (remainder & mask) << 8
            yield vector(f'{"idiv" if is_signed else "div"} {reg}', before, after, 0)


def decimal():
    for op, al, carry, aux in product(('daa', 'das', 'aaa', 'aas'),
                                      (0, 5, 6, 9, 10, 0x99, 0x9a, 0xff), (0, 1), (0, 1)):
        before = dict(ax=0x6500 | al, flags=carry + 16 * aux)
        low = aux or al % 16 > 9
        direction = 1 if op.endswith('a') else -1
        if op.startswith('d'):
            high = carry or al > 0x99
            result = (al + direction * (low * 6 + high * 96)) & 255
            cf = high or (op == 'das' and low and al < 6)
            flags = szp(result, 8) + 16 * low + cf
            yield vector(op, before, dict(ax=0x6500 | result, flags=flags), 0xd5)
        else:
            result = (before['ax'] + direction * 262 * low) & 0xff0f
            yield vector(op, before, dict(ax=result, flags=17 * low), 17)
    for base, al in product((1, 2, 8, 10, 16, 127), (0, 1, 42, 128, 255)):
        hi, lo = divmod(al, base)
        yield vector(f'aam {base}', dict(ax=al), dict(ax=hi * 256 + lo, flags=szp(lo, 8)), 0xc4)
        yield vector(f'aad {base}', dict(ax=hi * 256 + lo), dict(ax=al, flags=szp(al, 8)), 0xc4)


def miscellaneous():
    yield vector('xchg ax,bx', {}, dict(ax=INITIAL['bx'], bx=INITIAL['ax']))
    yield vector('push dx\npop word [cell]', {}, dict(cell=INITIAL['dx']))
    yield vector('wait', {}, {})
    yield vector('salc', {}, dict(ax=0x65ff))
    yield vector('salc', dict(flags=0), dict(ax=0x6500))
    yield vector('lock inc byte [cell]', dict(cell=0x70ff), dict(cell=0x7000, flags=0x55))
    for value in (0, 127, 128, 255):
        yield vector('cbw', dict(ax=value | 0x7700), dict(ax=signed(value, 8) & 65535))
        yield vector('cwd', dict(ax=value << 8), dict(dx=65535 if value >= 128 else 0))


def frames():
    for value, factor in product((-32768, -1, 0, 1, 32767), (-32768, -128, -1, 0, 127, 32767)):
        result = value * factor
        yield vector(f'imul dx,word [cell],{factor}', dict(cell=value & 65535),
                     dict(dx=result & 65535, flags=0x801 * (not -32768 <= result < 32768)), 0x801)
    for n in (-32768, -128, -1, 0, 127, 32767):
        yield vector(f'push word {n}\npop dx', {}, dict(dx=n & 65535))
    # verify both the saved sp value and the skipped popa slot.
    yield vector('mov bp,sp\npusha\nmov bp,sp\nmov ax,[bp+6]\nsub ax,[bp+4]\n'
                 'mov [cell],ax\nmov word [bp+6],0x1234\nmov bx,0\nmov dx,0\npopa',
                 {}, dict(cell=0), 0)
    for level in (0, 1, 2, 3, 31, 32, 255):
        yield vector(f'mov bx,sp\nenter 5,{level}\nsub bx,sp\nleave',
                     {}, dict(bx=7 + 2 * (level % 32)), 0)
    yield vector('mov bp,display\nenter 8,3\nmov ax,[bp-2]\nmov bx,[bp-4]\n'
                 'mov dx,[bp-6]\nsub dx,bp\nleave', {}, dict(ax=0x1234, bx=0x5678, dx=0), 0)


def original_cpu():
    # qemu tcg on the reference floppy leaves al=255 and ah=0 for d4 ff
    # with al=255. check the unsigned radix against integer arithmetic.
    yield vector('aam 255', dict(ax=255), dict(ax=256, flags=szp(0, 8)), 0xc4)
    yield vector('aad 255', dict(ax=256), dict(ax=255, flags=szp(255, 8)), 0xc4)
    # a divide fault on the 8086 returns to the following instruction.
    # neither output register may change before entering the handler.
    for op, registers in [('aam 0', {}), ('div bl', dict(bx=0)), ('idiv bx', dict(bx=0)),
                          ('div bl', dict(ax=256, bx=1)), ('div bx', dict(dx=1, bx=1)),
                          ('idiv bl', dict(ax=0x8000, bx=255)),
                          ('idiv bx', dict(dx=0x8000, ax=0, bx=65535))]:
        yield vector(op, registers | dict(cell=0), dict(cell=1))
    for op in ('int3', 'into', 'int 0x60'):
        yield vector(op, dict(cell=0), dict(cell=1))
    yield vector('into', dict(flags=0), {})


def assemble(folder, name, cases):
    # each case restores flags before the target instruction. mov and call
    # leave flags intact until the recorder can sample them.
    lines = ['bits 16', 'org 0x100', 'mov di,records']
    if name == 'ORIGINAL':
        # only the two private guest buses receive these synthetic vectors.
        lines += ['xor ax,ax', 'mov es,ax']
        for vector_id in (0, 3, 4, 0x60, 0x61):
            label = 'inner' if vector_id == 0x61 else 'outer'
            lines += [f'mov word [es:{vector_id * 4}],{label}', f'mov [es:{vector_id * 4 + 2}],cs']
    expected = bytearray()
    for op, before, after, mask in cases:
        lines += [f'mov ax,{before["flags"] | 0x202}', 'push ax', 'popf']
        lines += [f'mov {reg},{before[reg]}' for reg in ('ax', 'bx', 'cx', 'dx')]
        lines += [f'mov word [cell],{before["cell"]}', op, f'mov si,{mask}', 'call capture']
        expected += RECORD.pack(after['ax'], after['bx'], after['cx'], after['dx'],
                                after['cell'], after['flags'] & mask)
    lines += ['mov dx,records', f'mov cx,{len(expected)}', 'mov bx,1', 'mov ah,0x40', 'int 0x21',
              'mov ax,0x4c00', 'int 0x21', 'capture:', 'pushf', 'pop bp', 'and bp,si',
              'mov [di],ax', 'mov [di+2],bx', 'mov [di+4],cx', 'mov [di+6],dx',
              'mov ax,[cell]', 'mov [di+8],ax', 'mov [di+10],bp', 'add di,12', 'ret',
              'outer:', 'int 0x61', 'iret', 'inner:', 'inc word [cell]', 'iret',
              'dw 0x5678,0x1234', 'display:', 'cell: dw 0', 'records:']
    source, binary = folder / f'{name}.asm', folder / f'{name}.com'
    source.write_text('\n'.join(lines) + '\n')
    subprocess.run(['nasm', '-f', 'bin', source, '-o', binary], check=True)
    if binary.stat().st_size + len(expected) > 0xfe00:
        raise ValueError(f'{name} exceeds one guest segment')
    return binary.read_bytes(), expected


def exercise(folder):
    disk = folder / 'input.img'
    compare = reference.REFERENCE.is_file()
    shutil.copyfile(reference.REFERENCE if compare else ROOT / 'bin/disk.img', disk)
    suites = {'SHIFTS': list(shifts(False)), 'INTEGER': [*arithmetic(), *decimal(), *miscellaneous(), *frames()],
              'ORIGINAL': [*shifts(True), *original_cpu()]}
    outputs = {}
    for name, cases in suites.items():
        program, outputs[name] = assemble(folder, name, cases)
        subprocess.run(['mcopy', '-o', '-i', disk, '-', f'::{name}.COM'], input=program, check=True)
    for variant in (('reference',) if compare else ()) + ('native', 'assembly'):
        selected = [k for k in suites if k != 'ORIGINAL' or variant != 'reference']
        batch = '@echo off\r\n' + ''.join(f'{name}.com>{name}.bin\r\n' for name in selected)
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::AUTOEXEC.BAT'],
                       input=batch.encode() + b'echo commands complete\r\n', check=True)
        files = reference.boot(folder, disk, variant)
        total = 0
        for name in selected:
            cases = suites[name]
            actual, expected = files.get(name + '.BIN', b''), outputs[name]
            if len(actual) != len(expected):
                raise RuntimeError(f'{variant} {name} got {len(actual)} bytes, expected {len(expected)}')
            for n, case in enumerate(cases):
                pos = slice(n * RECORD.size, (n + 1) * RECORD.size)
                if actual[pos] != expected[pos]:
                    raise RuntimeError(f'{variant} {name} #{n} {case} '
                                       f'expected {expected[pos].hex()} got {actual[pos].hex()}')
            total += len(cases)
        print(f'{variant} passed {total} integer instruction cases')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
