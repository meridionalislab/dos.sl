from itertools import product
from pathlib import Path
import os
import re
import struct
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
REGS = 'ax cx dx bx sp bp si di es cs ss ds ip flags fs gs'.split()
BASE = dict.fromkeys(REGS, 0) | dict(cs=0x1000, ds=0x2000, es=0x3000, ss=0x4000,
                                    ip=0x100, sp=0xfffe, flags=0x202)


def vector(name, program, initial=None, expected=None, *, status=0x20, steps=64, mask=0xffff):
    code = bytes.fromhex(program)
    before = BASE | (initial or {})
    after = before | dict(ip=(before['ip'] + len(code)) & 0xffff) | (expected or {})
    assert len(code) <= 56 and before.keys() == after.keys() == BASE.keys()
    return name, struct.pack('<Hh16H16HHH56s', steps, status, *before.values(),
                             *after.values(), mask, len(code), code)


def arithmetic():
    # compare signed and unsigned sums independently of the flag bit formulas
    for wide, op, carry in product(range(2), range(8), range(2)):
        width = 8 << wide
        modulus = 1 << width
        sign = modulus // 2

        def signed(x):
            return x - modulus if x >= sign else x

        def compute(x, y):
            return (x + y, x | y, x + y + carry, x - y - carry,
                    x & y, x - y, x ^ y, x - y)[op]

        edges = (0, 1, 2, 15, 16, 17, sign - 1, sign, sign + 1, modulus - 2, modulus - 1)
        for x, y in product(edges, repeat=2):
            raw = compute(x, y)
            value = raw % modulus
            cf = not 0 <= raw < modulus
            af = not 0 <= compute(x % 16, y % 16) < 16
            of = not -sign <= compute(signed(x), signed(y)) < sign
            pf = (value % 256).bit_count() % 2 == 0
            flags = (0x602 + cf + 4 * pf + 16 * af + 64 * (value == 0)
                     + 128 * (value >= sign) + 2048 * of)
            yield vector(f'alu {width} {op} {x} {y} {carry}', f'{8 * op + wide:02x} d8 cd20',
                         dict(ax=x, bx=y, flags=0x602 + carry),
                         dict(ax=x if op == 7 else value, flags=flags),
                         mask=0xffef if op in (1, 4, 6) else 0xffff)


def branches():
    for cf, pf, zf, sf, of in product((False, True), repeat=5):
        flags = 0x202 + cf + 4 * pf + 64 * zf + 128 * sf + 2048 * of
        conditions = (of, cf, zf, cf or zf, sf, pf, sf != of, zf or sf != of)
        for code in range(16):
            taken = conditions[code // 2] != bool(code % 2)
            yield vector(f'near branch {code} flags {flags}', f'0f{0x80 + code:02x}0200 b001 cd20',
                         dict(flags=flags), dict(ax=0 if taken else 1))
            yield vector(f'conditional byte {code} flags {flags}', f'0f{0x90 + code:02x}c4 cd20',
                         dict(flags=flags, ax=0xbeef), dict(ax=0xef + 256 * taken))
            yield vector(f'branch {code} flags {flags}', f'{0x70 + code:02x}02 b001 cd20',
                         dict(flags=flags), dict(ax=0 if taken else 1))


def addressing():
    registers = dict(bx=0x2000, bp=0x4000, si=0x800, di=0x1000)
    bases = (0x2800, 0x3000, 0x4800, 0x5000, 0x800, 0x1000, 0x4000, 0x2000)
    segments = ('26', '2e', '36', '3e')
    for mode, rm, override in product(range(3), range(8), ('', *segments)):
        direct = mode == 0 and rm == 6
        displacement = (0, -8, 0x3008)[mode]
        address = 0x7ffe if direct else bases[rm] + displacement
        extra = ('fe7f' if direct else '', 'f8', '0830')[mode]
        words = ''.join(f'b8{seg}ab {seg}a3 {struct.pack("<H", address).hex()} ' for seg in segments)
        load = f'{override} 8b {64 * mode + rm:02x} {extra}'
        default = '36' if rm in (2, 3, 6) and not direct else '3e'
        selected = int(override or default, 16)
        yield vector(f'address {mode} {rm} {override}', words + load + ' cd20',
                     registers, dict(ax=0xab00 + selected))


def division():
    for width, signed in product((8, 16), (0, 1)):
        modulus = 1 << width
        minimum = -modulus // 2 if signed else 0
        maximum = minimum + modulus - 1
        for x, y in product((minimum - 1, minimum, 0, 1, 21, maximum, maximum + 1,
                             maximum * modulus, minimum * modulus), (-3, -1, 0, 1, 3, maximum)):
            if not signed and min(x, y) < 0:
                continue
            quotient = abs(x) // abs(y) if y else modulus
            quotient = -quotient if (x < 0) != (y < 0) else quotient
            valid = minimum <= quotient <= maximum
            r = (x - quotient * y) % modulus
            q = quotient % modulus
            initial = dict(bx=y % modulus, ax=x % 65536, dx=(x // 65536) % 65536 if width == 16 else 0)
            expected = dict(ax=q, dx=r) if width == 16 else dict(ax=q + r * 256)
            code = ('f7' if width == 16 else 'f6') + ('fb' if signed else 'f3')
            yield vector(f'divide {width} {signed} {x} {y}', code + (' cd20' if valid else ''),
                         initial, expected if valid else {}, status=0x20 if valid else -3,
                         mask=0xf72a if valid else 0xffff)


def interrupts():
    # install a handler at the instruction following the exit interrupt
    for number, call, initial in ((0x60, 'cd60', {}), (3, 'cc', {}), (1, 'f1', {}),
                                  (0, 'f7f3', {}), (4, 'ce', dict(flags=0xa03))):
        target = 0x100 + 14 + len(bytes.fromhex(call)) + 2
        offset = struct.pack('<HH', 4 * number, target).hex()
        segment = struct.pack('<H', 4 * number + 2).hex()
        entry = f'8ec3 26c706{offset} 268c0e{segment}'
        handler = '9c 5a b83412 cf'
        flags = initial.get('flags', 0x202)
        yield vector(f'interrupt frame {number}', f'{entry} {call} cd20 {handler}', initial,
                     dict(es=0, ip=target, ax=0x1234, dx=0xf000 | (flags & ~0x300)))
    yield vector('nested interrupt',
                 '8ec3 26c70680011e01 268c0e8201 26c70684012201 268c0e8601 '
                 'cd60 cd20 cd61 40 cf 42 cf',
                 expected=dict(es=0, ax=1, dx=1, ip=0x11e))

    yield vector('trace after flags', 'b80203 50 9d 40 41',
                 expected=dict(ax=0x303, flags=0x306, ip=0x106), status=1)
    yield vector('trace after stack pair', '8ed0 bc3412', dict(ax=0x5000, flags=0x302),
                 dict(ss=0x5000, sp=0x1234), status=1)
    yield vector('trace data segment', '8ed8 bc3412', dict(ax=0x5000, flags=0x302),
                 dict(ds=0x5000, ip=0x102), status=1)
    yield vector('trace repeat', 'f3aa', dict(cx=2, flags=0x302),
                 dict(cx=1, di=1, ip=0x100), status=1)
    yield vector('trace interrupt return',
                 '8ec3 26c70604001601 268c0e0600 b80203 50 9d 40 cd20 '
                 '55 89e5 816606fffe 5d 42 cf',
                 expected=dict(es=0, ax=0x303, dx=1, flags=0x206, ip=0x116))


def frames():
    for level in (0, 1, 2, 3, 30, 31, 32, 33, 255):
        for sp in (0, 0x200, 0xfffe):
            program = f'c82100{level:02x}'
            bp = (sp - 2) % 65536
            yield vector(f'enter {level} {sp}', program + ' cd20',
                         dict(bp=0x8888, sp=sp),
                         dict(bp=bp, sp=(bp - 2 * (level % 32) - 33) % 65536))
            yield vector(f'leave {level} {sp}', program + ' c9 cd20',
                         dict(bp=0x8888, sp=sp))
    yield vector('enter display', 'c746fe3412 c746fc7856 c8000003 8b46fe 8b56fc 8b5efa c9 cd20',
                 dict(bp=0x300), dict(ax=0x1234, dx=0x5678, bx=0xfffc))
    yield vector('push all layout', '60 5f 5e 5d 58 cd20',
                 dict(bp=0x4567, di=0xadd0, si=0xdabc), dict(ax=0xfffe, sp=0xfff6))
    yield vector('push all pop all', '60 31c0 31c9 31d2 31db 31ed 31f6 31ff 61 cd20',
                 dict(ax=1, cx=2, dx=3, bx=4, bp=5, si=6, di=7), dict(flags=0x246))
    yield vector('push original processor stack', '54 58 cd20', expected=dict(ax=0xfffc))
    yield vector('signed push', '6aff 5b cd20', expected=dict(bx=0xffff))
    for value in (-32768, -11, -10, 0, 10, 11, 32767):
        valid = -10 <= value <= 10
        code = 'c7060002f6ff c70602020a00 62060002'
        yield vector(f'bound {value}', code + (' cd20' if valid else ''), dict(ax=value & 65535),
                     {} if valid else dict(ip=0x10c), status=0x20 if valid else 5)
    yield vector('bound requires memory', '62c0', status=-1)


def multiply():
    for a, b in product((-32768, -129, -128, -1, 0, 1, 127, 128, 32767), repeat=2):
        result = a * b
        flags = 0x202 if -32768 <= result < 32768 else 0xa03
        initial = dict(ax=a & 65535, bx=b & 65535)
        expected = dict(ax=result & 65535, flags=flags)
        yield vector(f'imul register {a} {b}', '0fafc3 cd20', initial, expected)
        yield vector(f'imul word {a} {b}', f'69c3{struct.pack("<h", a).hex()} cd20', initial, expected)
        if -128 <= a <= 127:
            yield vector(f'imul byte {a} {b}', f'6bc3{a & 255:02x} cd20', initial, expected)


def bit_operations():
    for bit, initial in product((0, 1, 7, 8, 15, 16, 31, 255), (0, 0x1234, 0x8001, 65535)):
        mask = 1 << (bit % 16)
        flags = 0x202 + bool(initial & mask)
        for opcode, extension, result in ((0xa3, 4, initial), (0xab, 5, initial | mask),
                                          (0xb3, 6, initial & ~mask), (0xbb, 7, initial ^ mask)):
            before = dict(ax=initial, bx=bit)
            after = dict(ax=result, flags=flags)
            yield vector(f'bit reg {opcode} {bit} {initial}', f'0f{opcode:02x}d8 cd20', before, after)
            yield vector(f'bit imm {opcode} {bit} {initial}',
                         f'0fba{0xc0 + extension * 8:02x}{bit:02x} cd20', before, after)
    for index in (-32768, -17, -16, -15, -1, 0, 1, 15, 16, 17, 32767):
        address = (2 * (index // 16)) % 65536
        where = struct.pack('<H', address).hex()
        yield vector(f'bit string {index}', f'c706{where}0000 0fab1e0000 a1{where} cd20',
                     dict(bx=index & 65535), dict(ax=1 << (index % 16)))
    for bits in (0, 1, 0x8000, 0x1e0, 0xdead, 0xffff):
        first = (bits & -bits).bit_length() - 1 if bits else 0xaaaa
        last = bits.bit_length() - 1 if bits else 0xbbbb
        yield vector(f'bit scans {bits}', '0fbcc2 0fbdda cd20',
                     dict(ax=0xaaaa, bx=0xbbbb, dx=bits),
                     dict(ax=first, bx=last, flags=0x202 if bits else 0x242))


def extended():
    yield vector('extend byte', '0fb6c3 0fbed3 cd20', dict(bx=0x8080), dict(ax=128, dx=0xff80))
    yield vector('far extra segments', 'c70600023412 c70602027856 0fb4260002 0fb53e0002 cd20',
                 expected=dict(fs=0x5678, gs=0x5678, sp=0x1234, di=0x1234))
    yield vector('far stack', 'c70600023412 c70602027856 0fb2260002 cd20',
                 expected=dict(ss=0x5678, sp=0x1234))
    yield vector('move fs and gs', '8ee0 8eeb 8ce2 8ee9 8ce8 cd20',
                 dict(ax=0x7777, bx=0x8888, cx=0x9999),
                 dict(fs=0x7777, gs=0x9999, ax=0x9999, dx=0x7777))
    yield vector('extra segment stack', '0fa0 0fa8 0fa1 0fa9 cd20',
                 dict(fs=0x7777, gs=0x8888), dict(fs=0x8888, gs=0x7777))
    yield vector('extra segment prefixes', '64c7060002cdab 65c70600023412 64a10002 658b1e0002 cd20',
                 dict(fs=0x7777, gs=0x8888), dict(ax=0xabcd, bx=0x1234))
    yield vector('invalid extended opcode', '0fff', status=-1)
    yield vector('invalid fs move', '8ef0', status=-1)


def ports():
    yield vector('immediate port', 'b0a5 e621 e4a1 e421 cd20', expected=dict(ax=0xa5))
    yield vector('unassigned port', 'ef ed cd20', dict(dx=0x1f0, ax=0x1234), dict(ax=65535))
    yield vector('indexed cursor', 'ef b00c ee b00e ee ed cd20', dict(dx=0x3d4, ax=0x120e))
    yield vector('guest debug isolation', 'e6e9 e6f4 cd20', dict(ax=0x41))
    yield vector('port reset', 'e421 cd20', expected=dict(ax=255))
    yield vector('port byte strings', 'c70600021234 f36e b90200 f36c 26a10004 cd20',
                 dict(dx=0x61, si=0x200, di=0x400, cx=2), dict(ax=0x3434, si=0x202, di=0x402, cx=0))
    yield vector('port word strings', '36c70600020f34 fd 366f 6d 26a10004 cd20',
                 dict(dx=0x3d4, si=0x200, di=0x400), dict(ax=0x340f, si=0x1fe, di=0x3fe, flags=0x602))
    yield vector('port empty', 'f36c f36f cd20', dict(dx=0x61, si=0x200, di=0x400))


def adjust():
    # exercise both incoming carries and every invalid digit as well as valid bcd
    for op, al, carry, auxiliary in product((0x27, 0x2f, 0x37, 0x3f), range(256), range(2), range(2)):
        flags = 0x202 + carry + 16 * auxiliary
        low = al % 16 > 9 or auxiliary
        sign = 1 if op in (0x27, 0x37) else -1
        if op < 0x30:
            high = al > 0x99 or carry
            adjusted = (al + sign * (low * 6 + high * 96)) % 256
            cf = high or (op == 0x2f and low and al < 6)
            pf = adjusted.bit_count() % 2 == 0
            status = 0x202 + cf + 4 * pf + 16 * low + 64 * (adjusted == 0) + 128 * (adjusted >= 128)
            value = 0x6500 + adjusted
            mask = 0x7ff
        else:
            status = 0x202 + 17 * low
            value = (0x6500 + al + sign * low * 262) & 0xff0f
            mask = 0x713
        yield vector(f'adjust {op} {al} {flags}', f'{op:02x} cd20', dict(ax=0x6500 + al, flags=flags),
                     dict(ax=value, flags=status), mask=mask)
    for base, al in product((1, 2, 8, 10, 16, 255), range(256)):
        quotient, remainder = divmod(al, base)
        yield vector(f'adjust multiply {base} {al}', f'd4{base:02x} cd20', dict(ax=0x1200 + al),
                     dict(ax=256 * quotient + remainder, flags=0x202 + szp(remainder, 8)), mask=0x7c6)
        yield vector(f'adjust divide {base} {al}', f'd5{base:02x} cd20',
                     dict(ax=256 * quotient + remainder), dict(ax=al, flags=0x202 + szp(al, 8)), mask=0x7c6)
    yield vector('adjust divide by zero', 'd400', dict(ax=0x1234), status=-3)


def szp(value, width):
    even = (value % 256).bit_count() % 2 == 0
    return 4 * even + 64 * (value == 0) + 128 * (value >= (1 << (width - 1)))


def shifts():
    for width, op, carry in product((8, 16), (0, 1, 2, 3, 4, 5, 7), (0, 1)):
        mask = (1 << width) - 1
        sign = 1 << (width - 1)
        for value, count in product((0, 1, 0x42, sign, sign + 3, mask),
                                    (0, 1, 2, width - 1, width, width + 1, 32, 255)):
            before = dict(ax=value, cx=count, flags=0x6d6 + carry)
            code = f'{0xd2 + (width == 16):02x}{0xc0 + op * 8:02x} cd20'
            name = f'shift {width} {op} {carry} {value} {count}'
            if not count:
                yield vector(name, code, before)
                continue
            if op < 4:
                ring = width + (op >= 2)
                packed = value + (carry << width if op >= 2 else 0)
                offset = (-count if op % 2 else count) % ring
                rotated = ((packed << offset) | (packed >> (ring - offset))) % (1 << ring)
                result = rotated & mask
                cf = rotated >> width if op >= 2 else (result >> (width - 1) if op else result & 1)
                flags = 0x6d6
            else:
                signed = value - (1 << width) if op == 7 and value >= sign else value
                result = (value << count if op == 4 else signed >> count) & mask
                cf = ((value << count) >> width if op == 4 else signed >> (count - 1)) & 1
                flags = 0x602 + szp(result, width)
            of = bool((value ^ result) & sign)
            checked = 0xffff if count == 1 else 0xf7ff
            if op >= 4:
                checked &= 0xffef
            yield vector(name, code, before, dict(ax=result, flags=flags + cf + of * 2048), mask=checked)
    for right, register, count, value in product((0, 1), (0, 1), (0, 1, 2, 7, 15, 16, 32), (0, 0x137a, 0xcafe)):
        code = f'0f{0xa4 + 8 * right + register:02x}d8' + ('' if register else f'{count:02x}')
        name = f'double shift {right} {register} {count} {value}'
        source = 0x9867
        before = dict(ax=value, bx=source, cx=count, flags=0x6d7)
        if count % 32 == 0:
            yield vector(name, code + ' cd20', before)
            continue
        if right:
            result = ((value >> count) | (source << (16 - count))) & 65535
            cf = (value >> (count - 1)) & 1
        else:
            result = ((value << count) | (source >> (16 - count))) & 65535
            cf = (value >> (16 - count)) & 1
        flags = 0x602 + cf + szp(result, 16) + 2048 * bool((value ^ result) & 32768)
        yield vector(name, code + ' cd20', before, dict(ax=result, flags=flags),
                     mask=0xffef if count == 1 else 0xf7ef)


def programs():
    yield vector('dos write', 'ba0e01 b409 cd21 b8004c cd21',
                 expected=dict(ax=0x900, dx=0x10e, ip=0x107), status=0x21)
    yield vector('resume dos exit', '', expected=dict(ax=0x4c00, dx=0x10e, ip=0x10c), status=0x21)
    yield vector('loop', 'b90500 03c1 e2fc cd20', expected=dict(ax=15, flags=0x206))
    yield vector('stack call', 'e80200 cd20 b83412 50 5b c3',
                 expected=dict(ax=0x1234, bx=0x1234, ip=0x105))
    yield vector('call across segments', '9a1701ff0f cd20 b8aaaa cb',
                 expected=dict(ax=0xaaaa, ip=0x107))
    yield vector('indirect call', 'bb0701 ffd3 cd20 b81234 c3',
                 expected=dict(ax=0x3412, bx=0x107, ip=0x107))
    yield vector('release arguments', '50 51 e80200 cd20 c20400', expected=dict(ip=0x107))
    yield vector('word at bus boundary', 'a30f00 26a00000 8ad0 cd20',
                 dict(ds=0xffff, es=0, ax=0x1234), dict(ax=0x1212, dx=0x12))
    yield vector('instruction wrap', 'bb4567 cd20', dict(ip=0xffff), dict(bx=0x6745))
    yield vector('stack wrap', '50 5a cd20', dict(sp=0, ax=0xbeef), dict(dx=0xbeef))
    yield vector('segment stack', '0e 1f 16 07 cd20', expected=dict(ds=0x1000, es=0x4000))
    yield vector('load far pointer', 'c70600027856 c70602024523 c41e0002 cd20',
                 expected=dict(bx=0x5678, es=0x2345))
    yield vector('default segment', 'c746fe3412 3ec746fe7856 8b46fe 3e8b56fe cd20',
                 dict(bp=0x200), dict(ax=0x1234, dx=0x5678))
    yield vector('index wrapping', '8d40fe 8900 8b160100 cd20',
                 dict(bx=0xfffe, si=3), dict(ax=0xffff, dx=0xffff))
    yield vector('rep movsb budget', 'c706fe017856 f3a4 268b1e0002 cd20',
                 dict(cx=2, si=0x1fe, di=0x200),
                 dict(cx=1, si=0x1ff, di=0x201, ip=0x106), steps=2, status=-2)
    yield vector('resume rep movsb', '', expected=dict(si=0x200, di=0x202, bx=0x5678, ip=0x10f))
    yield vector('reverse fill', 'fd f3ab fc 268b160002 cd20',
                 dict(ax=0xbeef, cx=3, di=0x204), dict(cx=0, di=0x1fe, dx=0xbeef))
    yield vector('repne scasb', '26c70600024142 f2ae cd20', dict(di=0x200, cx=4, ax=66),
                 dict(di=0x202, cx=2, flags=0x246))
    yield vector('repe cmpsb', 'c70600024142 26c70600024143 f3a6 cd20',
                 dict(si=0x200, di=0x200, cx=4), dict(si=0x202, di=0x202, cx=2, flags=0x297))
    yield vector('rep empty', 'f3ac cd20', dict(ax=0xabcd, si=0x100))
    yield vector('inc carry', 'f9 40 48 cd20', expected=dict(flags=0x247))
    yield vector('group immediate', '83c0ff 83d000 cd20', dict(ax=1), dict(flags=0x202))
    yield vector('sign extension', '98 99 cd20', dict(ax=0x93), dict(ax=0xff93, dx=0xffff))
    yield vector('signed divide', '99 f7fb cd20', dict(ax=0xffaa, bx=3), dict(ax=0xffe4, dx=0xfffe))
    yield vector('byte divide', 'f6f3 cd20', dict(ax=34, bx=5), dict(ax=0x406))
    yield vector('product', 'f7e3 cd20', dict(ax=0xffff, bx=2), dict(ax=0xfffe, dx=1, flags=0xa03),
                 mask=0x801)
    yield vector('rotate carry', 'd1d0 d3d0 cd20', dict(ax=0x8000, cx=3), dict(ax=4), mask=0xf7ff)
    yield vector('shift count', 'd3f8 cd20', dict(ax=0x8000, cx=32), dict(ax=0xffff, flags=0x287),
                 mask=0xc5)
    yield vector('negate', 'f7d8 cd20', dict(ax=0x8000), dict(flags=0xa87))
    yield vector('flags stack', '9c 5b 9f cd20', expected=dict(bx=0xf202, ax=0x200))
    yield vector('divide by zero', 'f7f3', dict(ax=1), status=-3)
    yield vector('divide overflow', 'f6f3', dict(ax=256, bx=1), status=-3)
    yield vector('unsupported halt', 'f4', status=-1)
    yield vector('invalid segment move', '8ec8', status=-1)
    yield vector('prefix limit', '26' * 15, status=-1)
    yield vector('execution limit', 'ebfe', expected=dict(ip=0x100), status=-2)
    yield vector('zero budget', 'cd21', expected=dict(ip=0x100), steps=0, status=-2)


def tool(variable, name):
    local = ROOT / 'bin/tools' / name
    fallback = Path('/code/C++/meridionalis/slang/bin/tools') / name
    return os.environ.get(variable, local if local.is_file() else fallback)


def check_rules():
    checker = tool('SLANGCHECK_LLVM', 'slangcheck-llvm')
    resources = 'arena-bytes heap-bytes region-bytes static-bytes threads coroutines handles'
    limits = [flag for key in resources.split() for flag in ('--limit', f'{key}=0')]
    rules = (ROOT / 'src/kernel/cpu/cpu-rules.sl').read_text()
    entries = re.findall(r'^\(defn (cpu-[a-z-]+) ', rules, re.MULTILINE)
    if not entries or len(entries) != rules.count('(defn '):
        raise SystemExit('cpu entry list incomplete')
    # check every input of each pure rule and the machine code of the closed entry
    for entry in ['', *entries]:
        select = [f'--check-entry={entry}'] if entry else ['--machine-code']
        check = subprocess.run([checker, '--backend=sysv', '--restricted', '--work-limit=10000000',
                                '--limit', 'call-depth=6', *limits, *select, 'src/proofs/cpu.sl'],
                               cwd=ROOT, timeout=60, capture_output=True, text=True)
        if check.returncode != 1:
            raise SystemExit(f'cpu rule failed {entry}\n{check.stdout}{check.stderr}')

    print(f'cpu checked {len(entries)} rules')


def main():
    cases = [*programs(), *arithmetic(), *branches(), *addressing(), *division(), *interrupts(),
             *frames(), *multiply(), *bit_operations(), *extended(), *ports(), *adjust(), *shifts()]
    compiler = tool('SLANGSC', 'slangsc')
    check_rules()
    (ROOT / 'bin').mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='cpu-') as name:
        image, module = (Path(name) / f for f in ('kernel', 'vectors'))
        module.write_bytes(b''.join(data for _, data in cases))
        level = os.environ.get('OPT', 'flash')
        profile = level if level == 'flash' else '-' + level
        build = subprocess.run([compiler, profile, '--metal', '--generic-cpu',
                                '-o', image, 'tests/rigor/cpu.sl'],
                               cwd=ROOT, timeout=60)
        if build.returncode != 1:
            raise SystemExit('cpu build failed')
        run = subprocess.run(['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64',
                              '-m', '64M', '-kernel', image, '-initrd', module,
                              '-display', 'none', '-serial', 'none', '-monitor', 'none',
                              '-nic', 'none', '-no-reboot', '-debugcon', 'stdio',
                              '-device', 'isa-debug-exit,iobase=0xf4,iosize=4'],
                             stdout=subprocess.PIPE, timeout=20)
        if len(run.stdout) != 4:
            raise SystemExit(f'cpu boot failed {run.returncode} {run.stdout!r}')
        index, failure = divmod(int.from_bytes(run.stdout, 'little'), 256)
        if failure:
            field = ['ok', 'length', 'status', *REGS][failure]
            raise SystemExit(f'cpu case {index} {cases[index][0]} failed on {field}')
        if run.returncode != 1:
            raise SystemExit(f'cpu exit failed {run.returncode}')
    print(f'cpu passed {len(cases)} vectors')


if __name__ == '__main__':
    main()
