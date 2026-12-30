"""fcb and shell renames in place, including scan order after a collision."""

from pathlib import Path
import shutil
import subprocess
import tempfile

from chkdsk import Volume, put, word
from dos_services import client
import images
from listing import fixture
import reference
from system import screen

GROUPS = (
    ('ren', 'rename', 'ren /?', 'ren /w', 'ren ,', 'ren nosuch', 'ren a:', 'ren .',
     'ren foo /p', 'ren foo bar /p', 'ren foo bar qux'),
    ('ren nosuch foo', 'ren con xyz', 'ren x nul', 'ren z:foo xyz', 'ren a:foo a:xyz',
     r'ren foo box\x', r'ren box\x.txt a:x', r'ren box\x.txt z:x', r'ren box\x.txt box\y.txt',
     r'ren box\x.txt ..\y', r'ren box\x.txt \y'),
    (r'ren box\x.txt .', r'ren box\x.txt ..', r'ren box\x.txt ...', r'ren box\x.txt x.txt',
     r'ren box\x.txt z.txt', r'ren box\z.txt abc.txt', r'ren box\hide vis',
     r'ren box\sys system', r'ren box\zzz sub', r'ren box\sub newdir', 'ren box move'),
    (r'ren no\zzz z', r'ren box\x.txt\foo bar', r'ren z:\foo bar', r'ren z:\foo a:bar',
     'ren a: foobar', 'ren box\\ w', 'ren .. other', 'ren . other', r'ren \ other',
     r'ren \..\box\x.txt foo', 'ren box\\x.txt\\ foo'),
    (r'ren box\con bar', 'ren con nul', 'ren nul foo', r'ren box\x.txt con',
     r'ren box\x.txt nul.abc', r'ren box\x.txt .txt', r'ren box\x.txt abcdefghijkl.abcdef'),
    (r'ren box\zzz x,y', r'ren box\zzz xyz=abc', r'ren box\zzz hello /p', r'ren box\zzz=abc',
     'ren box/zzz hello', r'ren box\zzz "foo"', r'rename box\zzz,abc'),
    ('cd box', 'ren x.txt y.txt', 'ren y.txt sub', 'ren zzz xxx', 'ren w hide',
     'ren t.b sys', 'ren sub hello', 'ren foo bar/b', 'ren a:abc c:d', 'cd'),
    (r'ren box\x.txt xyz+a', r'ren box\x.txt c:xxx xx', 'ren z:x c:test', 'ren a:xxx b:test',
     'ren x z:', 'ren x B:target', 'ren foo A:bar', r'ren xxx abc\d', r'ren box\x.txt .foo', r'ren box\x.txt +', r'ren box\x.txt ='),
    (r'ren box\*.txt *.bak', r'rename box\*.bak *.xyz', r'ren box\t.b a.c', 'cd'),
    (r'ren box\zzz ..foo', r'ren box\zzz foo..bar', r'ren box\foo foo.+', 'cd'),
    (r'ren box\x.txt sub\xyz', 'cd', r'ren box\x.txt xxx',
     r'ren box\z.txt bar', r'ren box\zzz baz', 'cd'),
    (r'ren .\box\sub\..\x.txt x.bak', r'ren a:\box\z.txt z.bak',
     r'rename box\zz? ?q.*', r'ren box\*.abc *.txt', r'ren box\* *.new', 'cd'),
    *((r'ren box' + '\\' + masks,) for masks in (
        '*.txt *.bak', '*.txt y.*', '*.* q*.*', '* *.new', '*.* *.txt',
        'x.* *.txt', '?.* abc', '*.* x.*', '?.txt *.', '*.* *', '*.txt ????.bak',
        '?.txt ?b*.*', '*.txt *.???', '?.txt *.abc', 'zz? ?q.*', 'zzz *.???',
        'zzz T.B.', 'zzz *.txt')),
)
FCB_ERRORS = (2, 5, 0, 5, 5, 5, 5, 2, 2, 0, 5, 0, 0, 0)
REPORT = b''.join(bytes((255 if e else 0, e, 0)) for e in FCB_ERRORS)
LAYOUTS = ((12, 1, 1440), (12, 2, 1440), (16, 1, 4096))


def directory(disk, bits):
    vol = Volume(disk, bits)
    head = word(vol.buf, vol.entry(b'BOX        ') + 26)
    p = vol.data + (head - 2) * vol.unit
    return bytes(vol.buf[p:p + vol.unit])


def compare(commands, layout=None, guest=False, ports=reference.PORTS):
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
        fixture(disk, bits, ())
        before = directory(disk, bits)
        lines = ['@echo off', r'if exist \done goto finish', 'code.com', 'echo begin']
        if guest:
            put(disk, 'FCBTEST.COM', client(folder, 'rename_fcb'))
            lines.append('fcbtest >report')
        for i, command in enumerate(commands):
            lines.extend([f'{command}>\\f{i}.out', f'if errorlevel 8 echo high {i}',
                          f'if not errorlevel 7 echo low {i}'])
        lines.extend([r'echo ok>\done', ':finish', 'echo commands complete', ''])
        put(disk, 'AUTOEXEC.BAT', '\r\n'.join(lines).encode())
        expected = None
        for variant in variants:
            tree = reference.boot(folder, disk, variant)
            name = folder / f'{variant}.img'
            rows = screen(folder)
            errors = rows[rows.index(b'begin')+1:-2]
            assert not any(line.startswith((b'high ', b'low ')) for line in errors), (variant, errors)
            after = directory(name, bits)
            for i in range(0, len(before), 32):
                assert before[i+11:i+32] == after[i+11:i+32], (variant, 'metadata', i)
            files = {k: v for k, v in tree.items() if k.startswith('BOX/') or k.endswith('.OUT')}
            if guest:
                assert not errors and tree['REPORT'] == REPORT, (variant, errors, tree.get('REPORT'))
                assert files['BOX/RENAMED.DAT'] == b'xxx' and len(files['BOX/X.BAK']) == 1000
                assert files['BOX/ZQ.BIN'] == b'xx' and files['BOX/T.C'] == b'x'
            if expected is not None:
                assert errors == expected[0], (variant, commands, expected[0], errors)
                diff = list(reference.differences(variant, expected[1], files))
                assert not diff, (commands, diff)
                assert after == expected[2], (variant, commands, 'directory bytes')
            expected = errors, files, after
            if layout:
                again = folder / 'reboot'
                again.mkdir(exist_ok=True)
                assert reference.boot(again, name, variant) == tree
                assert directory(again / name.name, bits) == after
        print(variants, 'matched', '14 FCB renames' if guest else commands, layout or '')


def second_drive():
    # the source and destination lookups must keep distinct directory cursors.
    # more than a hundred entries force the outer scan across fat links.
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        first, second = folder / 'start.img', folder / 'other.img'
        shutil.copyfile(reference.REFERENCE, first)
        commands = (r'rename b:\box\*.txt *.bak', 'cd b:', r'ren b:\box\z.bak x.bak',
                    r'ren b:\box\f???.bak q*.*', 'cd b:', 'cd')
        fixture(first, 12, commands)
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', '12', second, '1440'], check=True)
        fixture(second, 12, (), page=True)
        expected = None
        for variant in ('reference', *reference.PORTS):
            tree = reference.boot(folder, first, variant, secondary=second)
            assert directory(first, 12) == directory(folder / f'{variant}.img', 12)
            rows = screen(folder)
            assert rows[rows.index(b'begin')+1:-2] == [b'Duplicate file name or file not found']
            other = folder / f'{variant}-b.img'
            subprocess.run(['fsck.fat', '-n', other], check=True)
            files = subprocess.check_output(['mdir', '-b', '-a', '-i', other, '::BOX']).splitlines()
            assert len([f for f in files if f.endswith(b'.BAK')]) == 112
            assert len([f for f in files if b'/Q' in f]) == 110
            actual = [tree[f'F{i}.OUT'] for i in range(len(commands))]
            assert actual == [b'', b'B:\\\r\n', b'', b'', b'B:\\\r\n', b'A:\\\r\n'], (variant, actual)
            if expected is None:
                expected = other.read_bytes()
            else:
                assert other.read_bytes() == expected, variant
        print('both ports matched all bytes of B after 222 renames and a duplicate')


def bad_mirror():
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        shutil.copyfile(images.ROOT / 'bin/disk.img', disk)
        put(disk, 'MIRROR.COM', client(folder, 'chk_mirror'))
        put(disk, 'AUTOEXEC.BAT', b'@echo off\r\necho Startup\r\n')
        put(disk, 'SAFE.TXT', b'keep me')
        before = disk.read_bytes()
        cases = [(b'mirror', b''), (b'if errorlevel 1 echo failed', b''),
                 (b'ren safe.txt *.bak', b'Access denied\r\n'),
                 (b'mirror', b''), (b'if errorlevel 1 echo failed', b'')]
        for variant in reference.PORTS:
            assert images.boot(folder, disk, cases, variant) == before
        print('both ports refused REN with inconsistent FAT mirrors')


if __name__ == '__main__':
    if reference.REFERENCE.is_file():
        for group in GROUPS:
            compare(group)
        compare((), guest=True)
        second_drive()
    else:
        print('original REN comparisons skipped because the archive is absent')
    for layout in LAYOUTS:
        compare((), layout, guest=True)
        compare(GROUPS[11], layout)
    bad_mirror()
