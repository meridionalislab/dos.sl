"""compare command's copy diagnostics, writes and status with the us release."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import time

from chkdsk import Volume, put
from dos_services import client
import images
from listing import fixture
import reference
from system import screen

A = b'Alpha\x00\x1aTAIL'
B = b'Beta\x1aTAIL2'
TEXT = b'Alpha\x00Beta\x1a'
ONE = b'        1 File(s) copied\r\n'
NONE = b'        0 File(s) copied\r\n'
LAYOUTS = ((12, 1, 1440), (12, 2, 1440), (16, 1, 4096))

MODES = tuple(f'copy *.txt{src} x{i}{dst}' for i, (src, dst) in enumerate(
    (a, b) for a in ('', '/a', '/b') for b in ('', '/a', '/b')))
PAIRED = (r'copy one\*.txt+two\*.abc *.try', r'copy one\*.txt+two\*.txt *.dup',
          r'copy one\*.txt+two\*.abc *.bak/b', r'copy /b one\*.txt+two\*.txt *.bin',
          r'copy one\*.txt+two\*.txt+two\*.abc *.mul')

# each case starts on its own copy of the disk. errorlevel 7 must survive
# syntax errors, a failed open, and successful writes to either drive.
GROUPS = (
    ('copy', 'copy /?', 'copy /x', 'copy /y xx', 'copy /a', 'copy /v', 'copy /ab',
     'copy /q abc foo', 'copy ,', 'copy missing', 'copy missing out'),
    (r'copy box\x.txt', r'copy box\x.txt x.txt', 'copy x.txt x.txt', 'copy x.txt',
     r'copy box\x.txt box', r'copy box\x.txt box\x.txt', 'copy box\\zzz box\\',
     'copy z:missing here', 'copy z:missing z:here', 'copy a.txt z:x'),
    (r'copy a.txt missing\x', r'copy foo\x out', r'copy a.txt b.bin\x',
     'copy a.txt b.bin c.bin', 'copy a.txt /X', 'copy a.txt +', 'copy +b.bin',
     'copy a.txt + no out', 'copy a.txt /a /b bin', 'copy a.txt /b /b x'),
    ('copy a.txt x1', 'copy a.txt x2/a', 'copy a.txt/a x3', 'copy a.txt /a x4/b',
     'copy /a a.txt x5', 'copy /b a.txt x6', 'copy a.txt x7 /v', 'copy /v a.txt x8',
     'copy a.txt/b x9/a', 'copy a.txt/v x10', 'copy a.txt/a/b x11'),
    ('copy a.txt+b.bin x1', 'copy a.txt + b.bin x2', 'copy /b a.txt+b.bin x3',
     'copy a.txt+b.bin x4/b', 'copy a.txt+b.bin/b x5', 'copy a.txt/b+b.bin x6',
     'copy a.txt/b+b.bin/a x7', 'copy a.txt/a+b.bin/b x8/a', 'copy a.txt+empty x9',
     'copy empty+a.txt x10', 'copy a.txt+missing x11'),
    ('copy empty x1', 'copy empty/a x2', 'copy nul x3', 'copy nul x4/a',
     'copy a.txt nul', 'copy nul+a.txt x6', 'copy empty b.bin', 'copy a.txt empty',
     'copy a.txt bin.ext', 'copy a.txt q.', 'copy a.txt a.x.y'),
    (r'copy box\x.txt box\z.txt', r'copy box\z.txt zcopy', r'copy box\hide hcopy',
     r'copy box\sys scopy', r'copy box\x.txt box\hide', r'copy box\x.txt box\sys',
     r'copy box\*.* box\sub', r'copy box\sub subcopy', r'copy box\w box\x.txt'),
    (r'copy box\*.TXT', r'copy box\*.txt *.bak', r'copy box\*.txt q*.*',
     r'copy box\*.txt all', r'copy box\*.txt all2 /b', r'copy /b box\*.txt all3',
     r'copy box\*.txt .', 'copy box\\*.txt box\\sub\\', r'copy box\*.txt box\sub\*.xxx'),
    (r'copy box\*.abc new.???', r'copy box\*.abc', r'copy box\zz? *', r'copy box\x.txt *.bak',
     r'copy box\x.txt .', r'copy box\x.txt box\sub', r'copy box\*.non n*.*',
     r'copy box\*.non foo', r'copy box\*.non', r'copy box\*.txt box\*.*'),
    ('copy a.txt + b.bin', 'copy a.txt+,,', 'copy a.txt + b.bin a.txt',
     'copy b.bin+a.txt b.bin', 'copy b.bin+a.txt a.txt', 'copy a.txt a.txt /a',
     'copy a.txt+a.txt x1', 'copy a.txt+ x2', 'copy a.txt ,x3'),
    (r'copy box x1', r'copy box x2/b', 'copy box\\ x3', r'copy box box\sub',
     r'copy box .', r'copy box\sub\*.* ..'),
    ('copy a.txt/= xx', 'copy a.txt /A:1 xx', 'copy a.txt /A /A x1', 'copy /b/a a.txt x2',
     'copy /v/v a.txt x3', 'copy /y a.txt x4', 'copy a.txt=xx', 'copy a.txt;xx',
     'copy a.txt,xx', 'copy "a.txt" xx', 'copy a.txt "xx"', 'copy a.txt + + b.bin test'),
    ('copy a.txt/a a1/a', 'copy /a/b a.txt a2', 'copy a.txt/b/a a3', 'copy a.txt/a/b a4',
     'copy a.txt /b /a a5', 'copy /a a.txt/b a6', 'copy /b a.txt/a a7',
     'copy a.txt /A + b.bin x8', 'copy /a a.txt x9/b', 'copy a.txt /v /V x10',
     'copy a.txt/a+b.bin/b x11', 'copy a.txt/b+b.bin/a x12/b'),
    ('copy a.txt + missing', 'copy missing+a.txt dx', 'copy a.txt+missing+b.bin test',
     'copy a.txt + missing a1', 'copy a.txt + z:xx a2', r'copy a.txt+foo\b a3',
     'copy a.txt + , x', 'copy a.txt+b.bin .', 'copy a.txt+b.bin box', 'copy a.txt+b.bin *.bak'),
    (r'copy box\*.TXT+box\*.ABC cat', r'copy box\*.txt+b.bin *.bak', r'copy a.txt+box\*.txt all',
     r'copy a.txt+box\*.txt *.old', r'copy box\*.txt+box\*.txt *.dup',
     r'copy box\*.txt+box\*.abc *.try', r'copy box\*.txt+missing *.foo',
     r'copy box\x.txt+box\z.txt', r'copy box\x.txt+box\z.txt *.ok'),
    ('copy a.txt xx /v', 'copy /v /v a.txt xx', 'copy/v a.txt /q xx', 'copy a.txt/x',
     'copy a.txt  /xy', 'copy a.txt q /x', 'copy a.txt    xx    /x', 'copy a.txt /v/v',
     'copy a.txt // xx', 'copy a.txt /', 'copy /? a b'),
    ('copy a.txt \\', 'copy a.txt a:', r'copy a.txt a:\box', 'copy a.txt ..',
     r'copy a.txt \non\x', 'copy x.y.z p', 'copy .no x', 'copy *:*', r'copy \foo foo',
     r'copy .\a.txt a.txt'),
    ('copy a*.txt out1', 'copy a*.txt out2/b', 'copy a*.txt *.txt', 'copy a*.txt *.bak',
     'copy a.* *.cpy', r'copy a.txt box\*.*', r'copy a.txt box\*', r'copy a.txt box\???',
     r'copy a.txt box\xxx.*', 'copy a.txt xx*.*', 'copy a.txt a.y.x'),
    ('copy a.txt out', 'copy empty out', 'copy empty+empty x', 'copy a.txt dev',
     'copy nul dev', 'copy a.txt x1', 'copy a.txt+missing x1', r'copy box\z.txt box\z.txt',
     r'copy a.txt ..\out', r'copy missing box\x.txt', r'copy missing missing\file'),
    (r'copy box\*', r'copy box\*. box\sub', r'copy box\sub\*.abc', r'copy box\xx*.*',
     r'copy box\abc*.*', r'copy box\zz? a.', r'copy box\*\a', r'copy box\missing z:xx',
     r'copy box\missing missing\file', r'copy box\missing\*.* missing2\file'),
    ('copy a.txt+B.bin a.txt', 'copy a.txt+a.txt', 'copy a.txt+,,', 'copy a.txt+;',
     'copy a.txt+,', 'copy a.txt+', 'copy a.txt+ +', 'copy a.txt+,b.bin x2',
     'copy a.txt + xx', 'copy a.txt+,, x4'),
    (r'copy \box\*.txt', r'copy a:box\*.txt *.x', r'copy a:\box\*.txt *.y',
     r'copy .\box\*.txt *.z', r'copy box\.', r'copy box\..\box\*.txt dest',
     r'copy \box', r'copy box\sub', r'copy a:\box\*.* miss\x'),
    (r'copy box\*.txt miss\x', r'copy box\*.txt foo\z', r'copy box\*.txt a.x.y',
     r'copy box\*.txt b.bin\x', r'copy box\*.txt box\z.txt', r'copy box\*.txt box\x.txt',
     r'copy box\*.txt nul', r'copy b.bin+empty box\z.txt', r'copy box\*.txt box\zz?'),
    ('copy a.txt+b.bin/a/b x1', 'copy /a a.txt/b/a x2', 'copy /b a.txt/a/b x3',
     'copy /b a.txt/a/b + b.bin x4', 'copy /a/b a.txt+b.bin x5', 'copy a.txt/b/a + b.bin x6',
     'copy a.txt+b.bin x7/a/b', 'copy a.txt/b+a.txt/b x8/a', 'copy /b a.txt+b.bin/a x9/a',
     'copy /a a.txt+b.bin/b x10/b'),
    MODES,
    (r'copy box\*.txt+box\*.txt *.bk', r'copy box\*.txt+box\z.txt+box\*.txt *.ck',
     r'copy box\*.txt+box\*.txt+box\z.txt *.dk', r'copy /b box\*.txt+box\*.txt *.ek',
     r'copy box\*.txt+box\*.txt *.fk/b'),
    ('copy empty empty', r'copy empty box\z.txt', r'copy box\zzz+nul new', 'copy nul+nul new',
     r'copy empty+b.bin box\z.txt', r'copy a.txt+empty box\z.txt', 'copy nul a.txt',
     'copy b.bin /a /b x', r'copy box\x.txt+,,', 'copy /v b.bin+,,'),
    (r'copy box\*.txt+,,', r'copy box\*.txt+,, *.gk', r'copy box\*.txt+,, all',
     r'copy box\*.txt+,, box\sub', r'copy box\*.txt+,, box\*.txt'),
    ('copy a.txt b.bin+x', 'copy x a.txt+b.bin', 'copy a.txt b.bin + a.txt', 'copy a.txt+b.bin c+x',
     'copy a.txt +xx out', 'copy /a+b.bin dx', 'copy a.txt /+x', 'copy a.txt /= xxx', 'copy a.txt /:1 xxx'),
    ('copy a.txt + x1 x1', 'copy a.txt + x2 + b.bin x2', 'copy missing+bad out', 'copy missing+bad',
     'copy b.bin + no no', 'copy b.bin + empty no2', 'copy a.txt + x3 a.txt',
     'copy a.txt + x4 a.txt', 'copy a.txt + x5 x6'),
    ('copy /b con xx', 'copy con /b yy', 'copy /b nul out', 'copy nul/b out2',
     'copy /b nul+empty out3', 'copy /b a.txt+nul ok', 'copy b.bin/b+con xx2',
     'copy /b a.txt+nul/a ok2', 'copy /a /b nul xx3'),
    ('copy /b nul xx', 'copy a.txt/b+nul yy', 'copy /b nul+a.txt xx2',
     'copy a.txt/b+nul/a xx3', 'copy /b nul/a xx4', 'copy /b/a nul test',
     'copy nul/b/a test2', 'copy nul: nn', 'copy /b a.txt+nul y', 'copy /b a.txt nul'),
    ('copy /a con/b xx', 'copy con/b xx /a', 'copy /b con.test t', 'copy /b con: dst',
     'copy /b nul: xx1', 'copy /b nul.test n1'),
    ('copy /b a.txt+con xx', 'copy /b a.txt+con a.txt', 'copy /b con+a.txt yy',
     'copy a.txt+con/b xx1', 'copy /b con one', 'copy /b con two', 'copy /b con three'),
    ('copy /b +b.bin x', 'copy /a +b.bin x', 'copy /b +a.txt y', 'copy /b a.txt+missing',
     'copy a.txt+missing a.txt /b', 'copy b.bin+missing/b', 'copy /b a.txt+b.bin b.bin',
     'copy /b a.txt+no no', 'copy /a a.txt+empty'),
    ('copy a.txt+no+b.bin', 'copy /a a.txt+no+b.bin', 'copy a.txt+missing/a+b.bin/b a.txt',
     'copy a.txt+missing/b+b.bin/a a.txt', 'copy /b a.txt+bad+b.bin a.txt/a'),
    ('copy a.txt+no+no', 'copy a.txt+no+no+b.bin a.txt', 'copy a.txt+b.bin+bad a.txt',
     'copy a.txt+a.txt+b.bin a.txt', 'copy a.txt+no+no a.txt', 'copy a.txt+no/b a.txt',
     'copy a.txt+bad/b a.txt/a'),
    ('copy a.txt+b.bin+c c', 'copy a.txt+x+b.bin x', 'copy a.txt+x+b.bin x',
     'copy a.txt+y+b.bin+no y', 'copy a.txt+z+no z', r'copy a.txt+.\foo foo'),
    ('copy a.txt+no a.txt', 'copy b.bin+missing/b b.bin', 'copy /b a.txt+no',
     'copy a.txt+no a.txt/b', 'copy b.bin+no/a b.bin/b', 'copy a.txt+empty a.txt',
     'copy a.txt+missing+b.bin a.txt'),
    (r'copy box\*.txt+.+ *.abc', r'copy box\*.txt+.+. *.abc'),
    (r'copy box\*.txt+box\*.txt+*.abc *.txt', r'copy box\*.txt+box\*.txt+*.abc *.tmp',
     r'copy box\*.txt+box\*.abc+*.abc *.txt'),
    (r'copy box\*.txt+*.txt *.txt', r'copy box\*.txt+. *.txt', r'copy box\*.txt+*.txt *.abc'),
    (r'copy box\*.txt+box\*.txt+*.foo *.abc', r'copy box\*.txt+box\*.txt+*.foo *.abc/b',
     r'copy box\*.txt+missing+*.txt *.tmp'),
    PAIRED,
)

PERSIST = ('copy /v a.txt exact', 'copy a.txt+b.bin text', 'copy /b a.txt + b.bin raw /v',
           r'copy box\*.txt box\sub', r'copy box\*.txt+box\*.txt *.dup',
           'copy empty zero', 'copy a.txt a.txt', 'copy /x', 'copy a.txt nul')
EXPECTED = {'EXACT': A, 'TEXT': TEXT, 'RAW': A+B, 'BOX/SUB/Z.TXT': b'xxx',
            'BOX/SUB/X.TXT': 1000*b'x', 'Z.DUP': b'xxxxxx\x1a', 'X.DUP': 2000*b'x'+b'\x1a',
            'F0.OUT': ONE, 'F5.OUT': NONE, 'F6.OUT': NONE, 'F7.OUT': b'', 'F8.OUT': ONE}


def prepare(disk, commands, layout=None):
    if layout is None:
        shutil.copyfile(reference.REFERENCE, disk)
        bits = 12
    else:
        bits, sectors, kib = layout
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                        disk, str(kib)], check=True)
    fixture(disk, bits, ())
    put(disk, 'A.TXT', A)
    put(disk, 'B.BIN', B)
    put(disk, 'EMPTY', b'')
    if commands == PAIRED:
        subprocess.run(['mmd', '-i', disk, '::ONE', '::TWO'], check=True)
        for directory in ('ONE', 'TWO'):
            for stem in ('Z', 'X'):
                for ext in (('TXT', 'ABC') if directory == 'TWO' else ('TXT',)):
                    name = f'{directory}/{stem}.{ext}'
                    put(disk, name, name.encode())
    if commands == MODES:
        put(disk, 'B.TXT', B)
    lines = ['@echo off', r'if exist \done goto finish', 'code.com', 'echo begin']
    for i, command in enumerate(commands):
        lines.extend([f'{command}>\\f{i}.out', f'if errorlevel 8 echo high {i}',
                      f'if not errorlevel 7 echo low {i}'])
    lines.extend([r'echo ok>\done', ':finish', 'echo commands complete', ''])
    put(disk, 'AUTOEXEC.BAT', '\r\n'.join(lines).encode())


def compare(commands, layout=None, ports=reference.PORTS):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        prepare(disk, commands, layout)
        variants = ports if layout else ('reference', *ports)
        expected = None
        for variant in variants:
            tree = reference.boot(folder, disk, variant)
            name = folder / f'{variant}.img'
            rows = screen(folder)
            errors = rows[rows.index(b'begin')+1:-2]
            assert not any(line.startswith((b'high ', b'low ')) for line in errors), (variant, errors)
            if expected is not None:
                assert errors == expected[0], (variant, commands, expected[0], errors)
                diff = list(reference.differences(variant, expected[1], tree))
                assert not diff, (commands, diff)
            expected = errors, tree
            if commands == PAIRED:
                assert tree['Z.TRY'] == b'ONE/Z.TXTTWO/Z.ABC\x1a'
                assert tree['X.TRY'] == b'TWO/X.TXTTWO/X.ABC\x1a'
            if commands == PERSIST:
                for key, data in EXPECTED.items():
                    assert tree.get(key) == data, (variant, key, tree.get(key))
                assert 'ZERO' not in tree
                assert errors == [b'File cannot be copied onto itself', b'Invalid switch -  /x']
                diskinfo = Volume(name, layout[0] if layout else 12)
                src, dst = diskinfo.entry(b'A       TXT'), diskinfo.entry(b'EXACT      ')
                assert diskinfo.buf[src+22:src+26] == diskinfo.buf[dst+22:dst+26]
                again = folder / 'reboot'
                again.mkdir(exist_ok=True)
                assert reference.boot(again, name, variant) == tree
        print(variants, 'matched', len(commands), 'COPY commands', layout or 'on the original disk')


def boundary(layout=None):
    """stop at a ctrl-z before, on and after a cluster or buffer boundary."""
    sizes = (0, 1, 511, 512, 513, 1023, 1024, 1025, 8191, 8192, 8193, 65535, 65536, 65537)
    variants = reference.PORTS if layout else ('reference', *reference.PORTS)
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        commands = [f'copy /v p{i}.bin/a+b.bin x{i}' for i in range(len(sizes))]
        prepare(disk, commands, layout)
        for i, size in enumerate(sizes):
            put(disk, f'P{i}.BIN', b'k'*size + b'\x1a\x00end')
        for variant in variants:
            tree = reference.boot(folder, disk, variant)
            rows = screen(folder)
            assert not rows[rows.index(b'begin')+1:-2], (variant, rows)
            for i, size in enumerate(sizes):
                assert tree[f'X{i}'] == b'k'*size + b'Beta\x1a', (variant, size)
                assert tree[f'F{i}.OUT'] == f'P{i}.BIN\r\nB.BIN\r\n'.encode() + ONE
        print(variants, 'passed', len(sizes), 'COPY marker positions', layout or 'on the original disk')


def console():
    """exercise named con handles through the keyboard, including redirection."""
    source = b'first\r\nsecond\x1aTAIL'
    lines = b'help\r\ntwo'
    text = source.split(b'\x1a')[0]
    edited = 'h e x backspace l p ret t w o ctrl+z ret'
    # each group fits on one screen. inspect echoed text and file contents
    # independently so a misplaced write to stdout cannot mask a lost byte.
    groups = (
        (('con: c0<src', edited, [b'help', b'two^Z'], lines, ONE),
         ('con c1/a', 'a f6 ret', [b'a^Z'], b'a\x1a', ONE),
         ('con.test c2', 'a tab b ret ctrl+z ret', [b'a       b', b'^Z'], b'a\tb\r\n', ONE),
         ('/a con c3', 'ctrl+z ret', [b'^Z'], None, NONE),
         ('con c4/b', 'a ret ctrl+z ret', [b'a', b'^Z'], b'a\r\n', ONE)),
        (('src con', '', [b'first', b'second'], None, ONE),
         ('/b src con:', '', [b'first', b'second\x1aTAIL'], None, ONE),
         ('src/a con.txt', '', [b'first', b'second'], None, ONE),
         ('src+con c3', 'b f6 ret', [b'b^Z'], text+b'b\x1a', b'SRC\r\nCON\r\n'+ONE),
         ('con+src c4', 'b f6 ret', [b'b^Z'], b'b'+text+b'\x1a', b'CON\r\nSRC\r\n'+ONE)),
    )
    variants = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
    for group in groups:
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            disk = folder / 'start.img'
            prepare(disk, (), None if 'reference' in variants else LAYOUTS[0])
            put(disk, 'SRC', source)
            commands = ['@echo off', 'code.com', 'echo begin']
            expected = []
            for i, (args, keys, rows, _, _) in enumerate(group):
                commands.extend([f'echo read{i}', f'copy {args}>f{i}.out', 'echo.',
                                 'if errorlevel 8 echo high', 'if not errorlevel 7 echo low'])
                expected.extend([f'read{i}'.encode(), *rows])
            put(disk, 'AUTOEXEC.BAT', '\r\n'.join([*commands, 'echo commands complete', '']).encode())
            for variant in variants:
                sent = set()

                def feed(channel, visible):
                    for i, (_, keys, *_) in enumerate(group):
                        if not keys or i in sent or f'read{i}'.encode() not in visible:
                            continue
                        sent.add(i)
                        time.sleep(0.2)
                        for key in keys.split():
                            codes = [dict(type='qcode', data=name) for name in key.split('+')]
                            reference.monitor(channel, 'send-key', keys=codes, **{'hold-time': 25})
                            time.sleep(0.12)

                tree = reference.boot(folder, disk, variant, feed=feed)
                rows = screen(folder)
                assert rows[rows.index(b'begin')+1:-2] == expected, (variant, rows)
                assert tree['SRC'] == source and not any(k.split('.')[0] == 'CON' for k in tree)
                for i, (args, _, _, data, out) in enumerate(group):
                    assert tree.get(f'C{i}') == data, (variant, args, tree.get(f'C{i}'))
                    assert tree[f'F{i}.OUT'] == out, (variant, args, tree[f'F{i}.OUT'])
    print(variants, 'passed ten COPY cases using named console handles')


def two_drives():
    commands = (r'copy /v box\*.txt b:\box\sub', r'copy /b a.txt+b:b.bin b:joined',
                r'copy b:\box\sub\*.txt *.bak', r'copy b:joined back /v',
                r'copy b:\box\sub\*.txt+b:\box\*.txt *.dup', r'copy b:\box\*.txt merged',
                r'copy b:\box\*.txt b:\box\sub\*.old', r'copy b:\box\sub\z.old zback',
                'cd', 'cd b:')
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        first, second = folder / 'start.img', folder / 'other.img'
        prepare(first, commands)
        prepare(second, (), LAYOUTS[0])
        put(second, 'B.BIN', b'Second\x1adisk')
        expected = None
        for variant in ('reference', *reference.PORTS):
            tree = reference.boot(folder, first, variant, secondary=second)
            errors = screen(folder)
            assert not errors[errors.index(b'begin')+1:-2], (variant, errors)
            assert tree['BACK'] == A + b'Second\x1adisk' and tree['ZBACK'] == b'xxx'
            assert tree['X.BAK'] == b'x'*1000 and tree['Z.DUP'] == b'xxxxxx\x1a'
            assert tree['MERGED'] == b'x'*1003 + b'\x1a'
            other = folder / f'{variant}-b.img'
            subprocess.run(['fsck.fat', '-n', other], check=True)
            out = folder / (variant+'-files')
            out.mkdir()
            subprocess.run(['mcopy', '-s', '-i', other, '::/', out], check=True)
            tree.update({'B:'+str(p.relative_to(out)): p.read_bytes() for p in out.rglob('*') if p.is_file()})
            if expected is not None:
                diff = list(reference.differences(variant, expected, tree))
                assert not diff, diff
            expected = tree
        print('both ports matched COPY in both directions across a pair of floppies')


def refuse_damage():
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        shutil.copyfile(images.ROOT / 'bin/disk.img', disk)
        put(disk, 'MIRROR.COM', client(folder, 'chk_mirror'))
        put(disk, 'AUTOEXEC.BAT', b'@echo off\r\necho Startup\r\n')
        put(disk, 'KEEP.BIN', b'preserve this')
        put(disk, 'INPUT.BIN', bytes(range(256))*8)
        before = disk.read_bytes()
        cases = [(b'mirror', b''), (b'if errorlevel 1 echo failed', b''),
                 (b'copy /v input.bin keep.bin', b'Access denied\r\n'+NONE),
                 (b'mirror', b''), (b'if errorlevel 1 echo failed', b'')]
        for variant in reference.PORTS:
            assert images.boot(folder, disk, cases, variant) == before
        # the joined stream would exceed the staging area. a failure must
        # preserve the old entry, its allocation chain and every other byte.
        put(disk, 'BIG', b'g'*800000)
        before = disk.read_bytes()
        cases = [(b'copy /b big+big+big+big+big+big keep.bin',
                  b'BIG\r\n'*6 + b'Insufficient disk space\r\n' + NONE)]
        for variant in reference.PORTS:
            assert images.boot(folder, disk, cases, variant) == before
        print('both ports preserved every disk byte after FAT mismatch and COPY overflow')


if __name__ == '__main__':
    if reference.REFERENCE.is_file():
        for group in GROUPS:
            compare(group)
        compare(PERSIST)
        boundary()
        two_drives()
    else:
        print('original COPY comparisons skipped because the archive is absent')
    for layout in LAYOUTS:
        compare(PERSIST, layout)
        boundary(layout)
    console()
    refuse_damage()
