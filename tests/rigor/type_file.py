"""type diagnostics and byte streams across the three command processors."""

from pathlib import Path
import shutil
import subprocess
import tempfile

from chkdsk import put
from listing import fixture
import reference
from system import screen

GROUPS = (
    ('type zero.bin', 'type empty.out', 'type part.bin', 'type ZERO.BIN',
     'type box\\sub\\..', 'type box\\zzz\\..', 'type box\\zzz..', 'type a:\\'),
    ('type', 'type ,', 'type /?', 'type /p', 'type /b abc', 'type absent',
     'type abc xyz', 'type abc ,', 'type foo=bar', 'type ;foo'),
    (r'type=box\zzz', 'type a:', 'type z:', r'type z:\non', 'type xyz /b',
     'type no+other', 'type=x', 'type +', 'type [', 'type ]', 'type .;a'),
    ('type box', 'type box\\', 'type .', 'type ..', 'type \\', r'type foo\oops',
     r'type box\x.txt\foo', r'type box\z.txt\..', r'type box\zzz.', r'type box\w'),
    (r'type box\zzz', r'type box\t.b', r'type box\hide', r'type box\sys',
     r'type box\z.txt', r'type box\sub', 'type nul', r'type box\nul', r'type foo\nul',
     'type nul.txt', r'type box\z', 'type .abc', r'type .\box\x.txt'),
    ('type *.*', 'type ?', r'type box\*', r'type box\?.?', r'type ?:\non',
     'type z:*', r'type abc\*', r'type box\zzz /p', r'type box\zzz next'),
    (r'type box\zzz,', r'type box\zzz=', r'type box/zzz', r'type box\zzz+txt',
     r'type box\zzz\x', r'type box\zzz...', r'type box\abcdeF12.abc~',
     r'type box\...', r'type box\.z', 'type "[bad]"'),
    (r'type ..\box\zzz', r'type \..\box\zzz', r'type box\.\zzz',
     r'type box\\zzz', 'type box\\zzz\\\\', r'type box\sub\..\zzz',
     r'type a:box\zzZ', r'type a:\box\z.txt', r'type box\zzz\.', r'type a:.'),
    (r'type\box\zzz', r'type.\box\zzz', r'type,box\zzz', r'type;box\zzz',
     'type *.* ', 'type z: x', 'type a::x', r'type box\zzz,/a', 'type :',
     'type a:foo:foo', 'type box\\sub\\'),
)
SIZES = (0, 1, 511, 512, 513, 1023, 1024, 1025, 8191, 8192, 8193)
BLOCK = bytes(range(26)) + bytes(range(27, 256))


def compare(commands, layout=None, binary=False, ports=reference.PORTS):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        variants = ports
        if layout is None:
            shutil.copyfile(reference.REFERENCE, disk)
            bits = 12
            variants = ('reference', *ports)
        else:
            bits, sectors, kib = layout
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            disk, str(kib)], check=True)
        fixture(disk, bits, commands)
        if binary:
            for n in SIZES:
                put(disk, f'D{n}.BIN', (BLOCK * 33)[:n] + b'\x1aAFTER')
            put(disk, 'END.BIN', BLOCK * 9)
        expected = None
        for variant in variants:
            tree = reference.boot(folder, disk, variant)
            rows = screen(folder)
            errors = rows[rows.index(b'begin')+1:-2]
            assert not any(line.startswith((b'high ', b'low ')) for line in errors), (variant, errors)
            result = errors, [tree[f'F{i}.OUT'] for i in range(len(commands))]
            if binary:
                assert not errors, (variant, errors)
                assert result[1] == [(BLOCK * 33)[:n] for n in SIZES] + [BLOCK * 9], variant
            if expected is not None:
                assert expected[0] == errors, (variant, commands, expected[0], errors)
                for command, want, got in zip(commands, expected[1], result[1]):
                    assert want == got, (variant, command, want[:32], got[:32])
            expected = result
        print(variants, 'matched', commands, layout or '')


if __name__ == '__main__':
    data = [f'type d{n}.bin' for n in SIZES] + ['type end.bin']
    if reference.REFERENCE.is_file():
        for group in GROUPS:
            compare(group)
        compare(data, binary=True)
    else:
        print('original TYPE comparisons skipped because the archive is absent')
    for layout in ((12, 1, 1440), (12, 2, 1440), (16, 1, 4096)):
        compare(data, layout, binary=True)
