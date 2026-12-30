"""compare ms-dos fc transcripts, return codes, input bytes and fat layouts."""

from pathlib import Path
import shutil
import subprocess
import tempfile

import images
import reference

FC = images.ROOT / 'bin/reference/FC.EXE'
SAME = b'fc: no differences encountered\r\n'
USAGE = b'usage: fc [/a] [/b] [/c] [/l] [/lbNN] [/w] [/t] [/n] [/NNNN] file1 file2\r\n'
BAD = b'fc: Incompatible switches\r\n'
# messages.asm emits a backslash and a lowercase n.
RESYNC = b'Resync failed.  Files are too different\\n'
BASE = b'head\r\nleft\r\nsync1\r\nsync2\r\n'
EXTENSIONS = ('BIN', 'SYS', 'COM', 'EXE', 'OBJ', 'LIB')
FILES = {
    'A': BASE, 'B': BASE.replace(b'left', b'right'), 'DIR/X': BASE,
    'C': BASE + b'extra\r\n', 'INSERT': b'new\n' + BASE, 'EMPTY': b'',
    'TABS': b'Test\t File   \n \t\r\nLine\r\n', 'WORDS': b'TestFile\nLine\n',
    'LOW': b'testfile\nlime\n', 'UP': b'TESTFILE\nLINE\n', 'SHORT': BASE.rstrip(),
    'OEM1': b'\x84\x81\x87\xa4', 'OEM2': b'\x8e\x9a\x80\xa5',
    'Z': BASE + b'\x1a', 'CTRL': b'A\0\x1a\xff\x0f', 'SMALL': b'A\0\x1a\x80',
    'L1': b'one\ntwo\nthree\nfour\nfive\nsix\nseven\n',
    'L3': b'one\n2\nthree\n4\nfive\nsix\nseven\n',
    'L2': b'one\n2\nthree\nfour\n5\nsix\nseven\n',
    'LONG1': b'x' * 128 + b'\r\n', 'LONG2': b'x' * 127 + b'\r\nxx\r\n',
    'BLOCK1': b'same\r\n' * 101 + BASE, 'BLOCK2': b'same\r\n' * 101 + BASE.replace(b'left', b'right'),
    **{f'FILE.{ext}': b'A\0\x1a\x80\xfe' for ext in EXTENSIONS},
}


def block(first, left, second, right):
    def section(name, lines):
        return b'***** ' + name + b'\r\n' + b''.join(line + b'\r\n' for line in lines)
    return section(first, left) + section(second, right) + b'*****\r\n\r\n'


def numbered(start, *lines):
    return [f'{i:5}:  '.encode() + text for i, text in enumerate(lines, start)]


LEFT = [b'head', b'left', b'sync1']
RIGHT = [b'head', b'right', b'sync1']
DIFF = block(b'a', LEFT, b'b', RIGHT)
HEX = b'00000003: 80 FF\r\n00000004: FE 0F\r\n'
# fc falls through main with level zero if all changes resynchronize.
# a final unmatched range and a binary difference both return one.
CASES = (
    ('', 1, USAGE), ('a', 1, USAGE), ('a b c', 1, USAGE), ('/?', 1, USAGE),
    ('a b/1/c', 1, USAGE), ('/L/B a b', 1, BAD), ('/n file.bin a', 1, BAD),
    ('/B /n a a', 1, BAD),
    ('NoOne absent', 1, b'fc: cannot open NoOne - No such file or directory\r\n'),
    ('a dir', 1, b'fc: cannot open dir - Permission denied\r\n'),
    ('a dir\\absent', 1, b'fc: cannot open dir\\absent - No such file or directory\r\n'),
    ('a a', 0, SAME), ('a A:\\DIR\\x', 0, SAME), ('a short', 0, SAME),
    ('a b', 0, DIFF), ('"a" "b"', 0, DIFF), ('/32 a b', 0, DIFF),
    ('/c/a a b/lb3', 0, DIFF), ('a b/lb0', 0, SAME),
    ('a b/lb2', 1, RESYNC + block(b'a', LEFT[:2], b'b', RIGHT[:2])),
    ('a b/lb1', 1, RESYNC + block(b'a', [b'left'], b'b', [b'right'])),
    ('/lb227 a b', 0, DIFF), ('/lb228 a b', 52, b'fc: out of memory\r\n\r\n'),
    ('/n a b', 0, block(b'a', numbered(1, *LEFT), b'b', numbered(1, *RIGHT))),
    ('a b/T', 0, block(b'a', [x + b'\r' for x in LEFT], b'b', [x + b'\r' for x in RIGHT])),
    ('a b/0', 1, block(b'a', [*LEFT, b'sync2'], b'b', [*RIGHT, b'sync2'])),
    ('/a /0 a b', 1, block(b'a', [b'head', b'...', b'sync2'], b'b', [b'head', b'...', b'sync2'])),
    ('a c', 1, block(b'a', [], b'c', [b'extra'])),
    ('a insert', 0, block(b'a', LEFT[:2], b'insert', [b'new', *LEFT[:2]])),
    ('insert a', 0, block(b'insert', [b'new', *LEFT[:2]], b'a', LEFT[:2])),
    ('a z', 1, block(b'a', [], b'z', [b'\x1a'])),
    ('/w tabs words', 0, SAME), ('tabs /c/w up', 0, SAME), ('/c oem1 oem2', 0, SAME),
    ('/w/n/c tabs low', 1, block(b'tabs', numbered(1, b'Test     File   ', b'Line'),
                                 b'low', numbered(1, b'testfile', b'lime'))),
    ('/t a short', 1, block(b'a', [b'sync1\r', b'sync2\r'], b'short', [b'sync1\r', b'sync'])),
    ('l1 l2', 0, block(b'l1', [b'one', b'two', b'three'], b'l2', [b'one', b'2', b'three'])
     + block(b'l1', [b'four', b'five', b'six'], b'l2', [b'four', b'5', b'six'])),
    ('l1 l3', 0, block(b'l1', [b'one', b'two', b'three', b'four', b'five'],
                       b'l3', [b'one', b'2', b'three', b'4', b'five'])),
    ('l1 l3/1', 0, block(b'l1', [b'one', b'two', b'three'], b'l3', [b'one', b'2', b'three'])
     + block(b'l1', [b'three', b'four', b'five'], b'l3', [b'three', b'4', b'five'])),
    ('/a l1 l3', 0, block(b'l1', [b'one', b'...', b'five'], b'l3', [b'one', b'...', b'five'])),
    ('long1 long2', 1, block(b'long1', [b'x' * 127, b'x'], b'long2', [b'x' * 127, b'', b'xx'])),
    ('block1 block2 /n', 0, block(b'block1', numbered(102, *LEFT), b'block2', numbered(102, *RIGHT))),
    ('/b empty nul', 0, SAME), ('/l file.bin ctrl', 0, SAME), ('file.sys/1 ctrl', 0, SAME),
    ('ctrl file.com', 0, SAME), ('/b /lb500 file.bin file.lib', 0, SAME),
    ('/b ctrl small', 1, b'00000003: FF 80\r\nfc: ctrl longer than small\r\n'),
    ('/B small ctrl', 1, b'00000003: 80 FF\r\nfc: ctrl longer than small\r\n'),
    *((f'file.{ext.lower()} ctrl', 1, HEX) for ext in EXTENSIONS),
)


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def run_batch(folder, port):
    disk = folder / 'source.img'
    original = port == 'reference'
    shutil.copyfile(reference.REFERENCE if original else images.ROOT / 'bin/disk.img', disk)
    if original:
        put(disk, 'FC.EXE', FC.read_bytes())
    subprocess.run(['mmd', '-i', disk, '::DIR'], check=True)
    for name, data in FILES.items():
        put(disk, name, data)
    batch = ['@echo off']
    expected = dict(FILES)
    levels = bytearray()
    for i, (args, level, output) in enumerate(CASES):
        batch += [f'fc {args}>o{i}', f'if errorlevel 1 echo {i}>>status',
                  f'if errorlevel 2 echo h{i}>>status']
        if level:
            levels.extend(f'{i}\r\n'.encode())
        if level > 1:
            levels.extend(f'h{i}\r\n'.encode())
            batch += [f'if errorlevel {level} echo y{i}>>status',
                      f'if errorlevel {level+1} echo n{i}>>status']
            levels.extend(f'y{i}\r\n'.encode())
        expected[f'O{i}'] = output
    batch.append('echo commands complete')
    put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(batch) + '\r\n').encode())
    actual = reference.boot(folder, disk, port)
    if not original and 'FC.EXE' in actual:
        raise RuntimeError(f'{port} had a copy of the guest FC')
    expected['STATUS'] = bytes(levels)
    differences = list(reference.differences(port, expected, {k: v for k, v in actual.items() if k in expected}))
    if differences:
        raise RuntimeError('\n'.join(differences))
    if not original:
        saved = folder / f'{port}.img'
        put(saved, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
        report = next(i for i, (args, _, _) in enumerate(CASES) if args == 'a b')
        with tempfile.TemporaryDirectory() as work:
            images.boot(Path(work), saved, [(f'type o{report}'.encode(), DIFF), (b'fc a b', DIFF)], port)
    print(f'{port} passed {len(CASES)} FC commands and return codes')


def layout(folder, port, width, kib, sectors):
    disk = folder / 'volume.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(width),
                    '-s', str(sectors), disk, str(kib)], check=True, stdout=subprocess.DEVNULL)
    put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    # deliberately leave a hole followed by an allocated cluster.
    put(disk, 'HOLE', b'123')
    put(disk, 'ISLAND', b'456')
    subprocess.run(['mdel', '-i', disk, '::HOLE'], check=True)
    original = bytes(range(256)) * 257
    changed = bytearray(original)
    offsets = (0, 511, 512, 1023, 1024, 65535, 65536, 65791)
    for i in offsets:
        changed[i] ^= 255
    put(disk, 'LEFT.BIN', original)
    put(disk, 'RIGHT', changed)
    report = ''.join(f'{i:08X}: {original[i]:02X} {changed[i]:02X}\r\n' for i in offsets).encode()
    cases = [(b'fc left.bin right', report), (b'if errorlevel 1 echo changed', b'changed\r\n'),
             (b'fc/b right right', SAME), (b'if errorlevel 1 echo unexpected', b'')]
    before = disk.read_bytes()
    if images.boot(folder, disk, cases, port) != before:
        raise RuntimeError(f'{port} FC changed the FAT{width} volume')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        if reference.REFERENCE.is_file() and FC.is_file():
            run_batch(Path(work), 'reference')
        else:
            print('FC original comparison skipped, need bin/reference/reference.img and FC.EXE')
        for variant in reference.PORTS:
            run_batch(Path(work), variant)
            for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
                with tempfile.TemporaryDirectory() as path:
                    layout(Path(path), variant, *geometry)
            print(f'{variant} FC left all three FAT layouts unchanged')
