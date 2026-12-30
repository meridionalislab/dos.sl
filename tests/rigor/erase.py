"""del and erase on private disks, including fcb masks and confirmation input."""

from pathlib import Path
import shutil
import subprocess
import tempfile

from chkdsk import put
from dos_services import client
import images
from listing import fixture
import reference
from system import screen

PROTECTED = {'BOX/SUB', 'BOX/Z.TXT', 'BOX/HIDE', 'BOX/SYS'}
FILES = PROTECTED | {'BOX/ZZZ', 'BOX/W', 'BOX/ABCDEF12.ABC', 'BOX/X.TXT', 'BOX/T.B'}
CASES = (
    ([r'del ..\box\x.txt', r'del \..\box\x.txt', r'del box\..\..\box\x.txt',
      r'del box\...', 'del box\\zzz\\', 'del box\\.\\', 'cd box', 'del ...'], '', FILES),
    (['cd box', r'del ..\box\x.txt'], '', FILES - {'BOX/X.TXT'}),
    ([r'del box\con', 'del clock$', r'del box\con.txt', r'del box\com1',
      r'del box\prn', r'del box\aux', r'del foo\con', 'del A:nul'], '', FILES),
    ([r'del box\?*.*', r'del box\????????.*', r'del box\*.???',
      r'del box\sub\..', r'del /p .\box\*.abc'], 'n', FILES),
    (['del', 'del /?', 'del /w', 'del /p', 'del ,', 'del a:', 'del z:',
      'del z:foo', 'del absent', r'del no\file', r'del box\z.txt\foo',
      'del non /p', 'del /p /p *', 'del con', 'del nul', 'del z.txt /w'], '', FILES),
    ([r'del box\*.txt', r'del box\hide', r'del box\sys', r'del box\z.txt',
      r'del box\x.txt', r'del box\x.txt', r'del box\z.*', r'del box\zz*',
      r'del box\?.?', r'del box\*.', r'del box\*.abc', r'del box\a*',
      r'del box\a.*'], '', PROTECTED),
    ([r'del box\z', r'del box\x', r'del box\zzz', r'del box\z.', r'del box\?',
      'del no no', r'del no\*.*', r'del z:\*', r'del box\*.abc /?', 'del .abc',
      'del /p /p', 'del;foo', 'del=box', 'erase /s'], '', FILES - {'BOX/ZZZ', 'BOX/W'}),
    (['del foo /w /p', 'del ,test', 'del ,foo bar', 'del x=2', 'del /p/p',
      'del /p:yes', 'del /p /p foo', 'del /a foo', 'del foo /p /p', 'del /p /w foo'],
     '', FILES),
    (['del box'], 'n', FILES),
    (['del box'], 'xy', PROTECTED),
    ([r'erase box\*.*'], 'N', FILES),
    ([r'erase box\*.*'], 'Y', PROTECTED),
    ([r'del box\*'], '', FILES - {'BOX/W', 'BOX/ZZZ'}),
    ([r'del /p box\*.txt'], 'ny', FILES - {'BOX/X.TXT'}),
    ([r'del /p box\*.txt'], 'xy', FILES),
    ([r'del/p box\*.*'], 'nynyyy', PROTECTED | {'BOX/W'}),
    ([r'del box\zzz /p'], 'n', FILES),
    ([r'del box\sub', r'del box\sub /p', 'del box\\'], 'y', FILES),
    (['cd box', 'del *.*'], 'y', PROTECTED),
    (['cd box', 'del ????????.???'], 'n', FILES),
    (['cd box', 'erase *'], '', FILES - {'BOX/ZZZ', 'BOX/W'}),
    (['cd box', 'del .'], 'n', FILES),
    (['cd box', 'del *.txt', 'del *.txt'], '', FILES - {'BOX/X.TXT'}),
    (['cd box', 'del * /p'], 'ny', FILES - {'BOX/W'}),
    ([r'del \box\*.abc /p'], 'Y', FILES - {'BOX/ABCDEF12.ABC'}),
    ([r'del box\z.*', r'del box\z*.*', r'del box\z*.txt', r'del box\hide /p'],
     'y', FILES - {'BOX/ZZZ'}),
)


def run(folder, disk, variant, commands, names, reboot):
    tree = reference.boot(folder, disk, variant)
    actual = {k for k in tree if k.startswith('BOX/')}
    assert actual == names, (variant, commands, actual ^ names)
    rows = screen(folder)
    errors = rows[rows.index(b'begin')+1:-2]
    assert not any(line.startswith((b'high ', b'low ')) for line in errors), (variant, errors)
    if reboot:
        again = folder / 'reboot'
        again.mkdir(exist_ok=True)
        cold = reference.boot(again, folder / f'{variant}.img', variant)
        assert tree == cold, (variant, commands, 'changes after reboot')
    return errors, {k: v for k, v in tree.items() if k.startswith('BOX/') or k.endswith('.OUT')}


def exercise(commands, answers, names, layout=None, cancel=None):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'start.img'
        variants = reference.PORTS
        if layout:
            bits, sectors, kib = layout
            subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', str(bits), '-s', str(sectors),
                            disk, str(kib)], check=True)
        elif reference.REFERENCE.is_file():
            bits = 12
            shutil.copyfile(reference.REFERENCE, disk)
            if cancel is None:
                variants = ('reference', *variants)
        else:
            return
        fixture(disk, bits, ())
        lines = ['@echo off', r'if exist \done goto finish', 'code.com', 'echo begin']
        for i, command in enumerate(commands):
            lines.extend([f'{command} <\\keys >\\f{i}.out', f'if errorlevel 8 echo high {i}',
                          f'if not errorlevel 7 echo low {i}'])
        lines.extend([r'echo ok>\done', ':finish', 'echo commands complete', ''])
        data = (''.join(key + '\r\n' for key in answers) + 'n\r\n' * 8).encode()
        put(disk, 'KEYS', data if cancel is None else cancel)
        put(disk, 'AUTOEXEC.BAT', '\r\n'.join(lines).encode())
        expected = None
        for variant in variants:
            result = run(folder, disk, variant, commands, names, bool(layout))
            if expected is not None:
                assert result[0] == expected[0], (variant, commands, expected[0], result[0])
                diff = list(reference.differences(variant, expected[1], result[1]))
                assert not diff, (commands, diff)
            expected = result
        print(variants, 'matched', commands, 'with', repr(answers if cancel is None else cancel), layout or '')


def second_drive():
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        first, second = folder / 'start.img', folder / 'other.img'
        shutil.copyfile(reference.REFERENCE, first)
        fixture(first, 12, ())
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', '12', second, '1440'], check=True)
        fixture(second, 12, ())
        put(first, 'KEYS', b'n\r\ny\r\n')
        put(first, 'NO', b'n\r\nn\r\n')
        put(first, 'OTHER.TXT', b'leave alone')
        put(first, 'AUTOEXEC.BAT', b'@echo off\r\ndel b:\\box\\*.txt /p <keys >f.out\r\n'
                                   b'del /p b:\\box\\*.txt <no >g.out\r\n'
                                   b'cd b:>after.out\r\necho commands complete\r\n')
        expected = None
        for variant in ('reference', *reference.PORTS):
            tree = reference.boot(folder, first, variant, secondary=second)
            assert {k for k in tree if k.startswith('BOX/')} == FILES
            assert tree['OTHER.TXT'] == b'leave alone'
            other = folder / f'{variant}-b.img'
            subprocess.run(['fsck.fat', '-n', other], check=True)
            result = tree['F.OUT'], other.read_bytes()
            if expected is None:
                assert b'B:\\BOX\\X.TXT' in result[0]
                assert result[1] != second.read_bytes()
                # with a leading /p, the release uses the default fcb drive.
                assert tree['G.OUT'] == b'\r\nA:\\OTHER.TXT,    Delete (Y/N)?n\r\r\n'
                assert tree['AFTER.OUT'] == b'B:\\BOX\r\n'
                expected = result
            else:
                assert result[0] == expected[0], (variant, result[0], expected[0])
                assert result[1] == expected[1], variant
                assert tree['G.OUT'] == b'\r\nB:\\BOX\\Z.TXT,    Delete (Y/N)?n\r\r\n'
                assert tree['AFTER.OUT'] == b'B:\\\r\n'
        print('DEL path /P matched DOS on A and B. Leading /P keeps the explicit drive on both ports')


def interactive(variant):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'local.img'
        shutil.copyfile(images.ROOT / 'bin/disk.img', disk)
        put(disk, 'MIRROR.COM', client(folder, 'chk_mirror'))
        put(disk, 'AUTOEXEC.BAT', b'@echo off\r\necho Startup\r\n')
        put(disk, 'SAFE.TXT', b'keep me')
        before = disk.read_bytes()
        cases = [(b'mirror', b''), (b'if errorlevel 1 echo failed', b''),
                 (b'del safe.txt', b'Access denied\r\n'),
                 (b'mirror', b''), (b'if errorlevel 1 echo failed', b'')]
        assert images.boot(folder, disk, cases, variant) == before
        # send each answer only after seeing its prompt, with no redirection.
        warning = b'All files in directory will be deleted!\r\nAre you sure (Y/N)?'
        question = b',    Delete (Y/N)?'
        steps = [(b'md sample', b'\r\nA>'),
                 (b'echo hello>sample\\first.txt', b'\r\nA>'),
                 (b'echo world>sample\\next.txt', b'\r\nA>'),
                 (b'del sample', b'\r\n' + warning), (b'n', b'\rA>'),
                 (b'del/p sample\\*.txt', b'\r\n\r\nA:\\SAMPLE\\FIRST.TXT' + question),
                 (b'n', b'\r\r\nA:\\SAMPLE\\NEXT.TXT' + question), (b'y', b'\r\r\nA>'),
                 (b'del sample', b'\r\n' + warning), (b'Y', b'\r\r\nA>'),
                 (b'rd sample', b'\r\nA>')]
        with subprocess.Popen([images.ROOT / 'run.sh', variant, disk], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as guest:
            try:
                images.receive(guest, b'A>')
                for command, response in steps:
                    guest.stdin.write(command + b'\r')
                    guest.stdin.flush()
                    got = images.receive(guest, response[-2:])
                    assert got == command + response, (variant, got)
            finally:
                guest.terminate()
                guest.wait(timeout=5)
        assert disk.read_bytes() == before
        print(variant, 'passed interactive DEL and refused deletion with mismatched FATs')


if __name__ == '__main__':
    if reference.REFERENCE.is_file():
        for case in CASES:
            exercise(*case)
        second_drive()
        # a partial line at eof cannot authorize a deletion.
        for data in (b'', b'Y', b'\x03', b'\x1a'):
            exercise(['del box'], '', FILES, cancel=data)
    else:
        print('original DEL comparisons skipped because the archive is absent')
    for layout in ((12, 1, 1440), (12, 2, 1440), (16, 1, 4096)):
        exercise([r'del/p box\*.*'], 'nynyyy', PROTECTED | {'BOX/W'}, layout)
    for port in reference.PORTS:
        interactive(port)
