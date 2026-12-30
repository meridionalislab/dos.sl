"""compare scripted line edits, command output and fat backups after shutdown."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import images
import reference

TEXT = b'first\r\nsecond\r\nthird\r\nlast\r\n'
ADD = b'inserted\r\nextra\r\n\x1a'
# input sessions are raw byte streams. q and ? read a single character,
# so a pending line feed is echoed and the question is repeated.
SESSIONS = (
    (None, b'i\r\none\r\ntwo\r\n\x1a\r\nl\r\ne'),
    (TEXT, b'2,3d\r\n1i\r\nnew\r\n\x1a\r\nl\r\ne'),
    (TEXT, b'2\r\nchanged\r\nl\r\ne'),
    (TEXT, b'2d\r\nq\r\ny'),
    (b'unterminated', b'l\r\ne'),
    (b'hello\x1aomitted', b'l\r\ne'),
    (b'one\ntwo\n', b'l\r\ne'),
    (b'', b'l\r\ne'),
    (TEXT, b'1,3,5c\r\n1,2,4m\r\nl\r\ne'),
    (TEXT, b'sthird\r\n1,#ri\x1aX\r\nl\r\ne'),
    (TEXT, b'0d\r\n4,2l\r\nz\r\n1e\r\n1,3,2c\r\n1,2,,3c\r\n1,2;foo\r\ne'),
    (None, b'q\r\ny'),
    (TEXT, b'a\r\n1w\r\n2d\r\nl\r\ne'),
    (TEXT, b'#i\r\nend\r\n\x1a\r\n1,2p\r\ne'),
    (TEXT, b'1,2,4,2c\r\n1,2d;1l\r\ne'),
    (TEXT, b'3,4,1m\r\n1,2l;3,4d\r\ne'),
    (TEXT, b'2\r\n\r\n-1,+2l\r\n.d\r\ne'),
    (TEXT, b'1,#ss\r\ns\r\n1,#rz\x1ax\r\ne'),
    (TEXT, b'1,#?rs\x1aS\r\nynyL\r\ne'),
    (TEXT, b'1,#?ss\r\nnyl\r\ne'),
    (TEXT, b'1,#rt\x1aX\x1al\r\ne'),
    (TEXT, b'2t add.txt\r\nl\r\ne'),
    (TEXT, b'1,#d\r\nl\r\ne'),
    (TEXT, b'1,2,3,9999c\r\n2tbad\r\ne'),
    (TEXT, b'i\r\nadd\r\n\x1a\r\ne'),
    (TEXT, b'e'),
    (None, b'e'),
    (b'head\x1amiddle\r\nend\x1a', b'l\r\ne'),
    (TEXT, b'1i\r\nquote\x16A\x16a\x16Z\r\n\x1a\r\nl\r\ne'),
    (TEXT, b'1i\r\n\x16Bxyz\r\n\x1a\r\n1r\x16B\x1a\x16C\r\nl\r\ne'),
    (TEXT, b'2t add.txt;1,2l\r\ne'),
    (TEXT, b'1,#ssecond\r\n1,2,4c\r\n1,#s\r\ne'),
    (TEXT, b'1rfirst\x1aON\r\n1,2,4c\r\n1,#rse\r\ne'),
    (TEXT, b'1i\r\n\x16@abc\x16\r\n\x1a\r\nl\r\ne'),
)
ERRORS = (('', b'File name must be specified\r\n'),
          ('old.bak', b'Cannot edit .BAK file--rename file\r\n'),
          ('z:foo', b'Invalid drive or file name\r\n'),
          ('bad\\file', b'Invalid drive or file name\r\n'),
          ('file /x', b''))


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def prepare(disk):
    commands = ['@echo off', 'echo EDLIN diagnostics']
    put(disk, 'ADD.TXT', ADD)
    for i, (source, script) in enumerate(SESSIONS):
        if source is not None:
            put(disk, f'F{i}.TXT', source)
        put(disk, f'S{i}.SCR', script + b'\r\n')
        operand = '/B f27.txt /B/b' if i == 27 else f'f{i}.txt'
        commands += [f'edlin {operand}<s{i}.scr>o{i}.txt',
                     f'if errorlevel 1 echo {i}>>status',
                     f'if errorlevel 255 echo {i}>>high']
    for i, (arg, _) in enumerate(ERRORS):
        commands += [f'edlin {arg}<s25.scr>g{i}.out',
                     f'if errorlevel 255 echo G{i}>>high']
    put(disk, 'F2.BAK', b'old backup')
    put(disk, 'F24.BAK', b'locked')
    for name in ('F24.BAK', 'F25.TXT'):
        subprocess.run(['mattrib', '-i', disk, '+r', '::' + name], check=True)
    commands.append('echo commands complete')
    put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(commands) + '\r\n').encode())


def check(variant, actual, folder):
    cells = (folder / 'screen').read_bytes()[::2]
    rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
    expected = [b'EDLIN diagnostics', b'Insufficient memory', b'File not found',
                b'Access denied  - F24.BAK', b'Invalid parameter', b'commands complete', b'A>']
    if [row for row in rows if row][-len(expected):] != expected:
        raise RuntimeError(f'{variant} unexpected EDLIN diagnostics {rows!r}')
    required = {
        'F0.TXT': b'one\r\ntwo\r\n\x1a', 'F1.TXT': b'new\r\nfirst\r\nlast\r\n\x1a',
        'F2.TXT': TEXT.replace(b'second', b'changed') + b'\x1a', 'F3.TXT': TEXT,
        'F4.TXT': b'unterminated\r\n\x1a', 'F5.TXT': b'hello\r\n\x1a', 'F7.TXT': b'\r\n\x1a',
        'F8.TXT': b'third\r\nfirst\r\nsecond\r\nlast\r\nfirst\r\nsecond\r\nthird\r\n\x1a',
        'F9.TXT': TEXT.replace(b'i', b'X') + b'\x1a', 'F12.TXT': TEXT.replace(b'third\r\n', b'') + b'\x1a',
        'F18.TXT': b'firSt\r\nsecond\r\nthird\r\nlaSt\r\n\x1a',
        'F21.TXT': TEXT.replace(b'second', ADD[:-1] + b'second') + b'\x1a',
        'F22.TXT': b'\x1a', 'F23.TXT': TEXT + b'\x1a', 'F24.TXT': TEXT, 'F24.BAK': b'locked',
        'F25.TXT': TEXT, 'O25.TXT': b'File is READ-ONLY\r\n', 'F26.TXT': b'\x1a',
        'F27.TXT': b'head\r\n\x1a', 'F28.TXT': b'quote\x01a\x1a\r\n' + TEXT + b'\x1a',
        'F29.TXT': b'\x03xyz\r\n' + TEXT + b'\x1a',
        'F30.TXT': TEXT.replace(b'second', ADD[:-1] + b'second') + b'\x1a',
        'F33.TXT': b'\0abc\r\n' + TEXT + b'\x1a',
        'O0.TXT': (b'New file\r\n*i\r\n       1:*one\r\n       2:*two\r\n       3:*^Z\r\n'
                   b'*l\r\n       1: one\r\n       2: two\r\n*e\r\n'),
        'STATUS': b'24\r\n25\r\n', 'HIGH': b'24\r\n25\r\nG0\r\nG1\r\nG2\r\nG3\r\nG4\r\n',
    }
    for i, (_, result) in enumerate(ERRORS):
        required[f'G{i}.OUT'] = result
    for i, (source, _) in enumerate(SESSIONS):
        if source is not None and i not in (3, 24, 25):
            required[f'F{i}.BAK'] = source
        if not actual.get(f'O{i}.TXT'):
            raise RuntimeError(f'{variant} missing EDLIN transcript {i}')
    for name in ('F0.BAK', 'F3.BAK', 'F11.TXT', 'F11.BAK', 'F25.BAK', 'F26.BAK'):
        if name in actual:
            raise RuntimeError(f'{variant} unexpected {name}')
    failures = list(reference.differences(variant, required, {n: actual[n] for n in required if n in actual}))
    if failures:
        raise RuntimeError('\n'.join(failures))


def sessions(folder):
    expected = None
    original = reference.REFERENCE.is_file()
    for variant in (('reference', *reference.PORTS) if original else reference.PORTS):
        disk = folder / 'source.img'
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else images.ROOT / 'bin/disk.img', disk)
        prepare(disk)
        result = reference.boot(folder, disk, variant)
        if variant != 'reference' and 'EDLIN.COM' in result:
            raise RuntimeError('the guest editor was available on the port disk')
        check(variant, result, folder)
        actual = {name: data for name, data in result.items()
                  if (name.startswith(('F', 'O', 'G', 'S')) and name.split('.')[0][1:].isdigit())
                  or name in ('STATUS', 'HIGH', 'ADD.TXT') or name.endswith('.$$$')}
        if expected is None:
            expected = actual
        failures = list(reference.differences(variant, expected, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
    comparison = 'with MS-DOS 4.00' if original else 'without the optional MS-DOS floppy'
    print(f'{len(SESSIONS) + len(ERRORS)} EDLIN sessions passed on both ports {comparison}')


def layout(folder, port, width, size, sectors):
    disk = folder / 'test.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(width),
                    '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
    subprocess.run(['mmd', '-i', disk, '::SUB'], check=True)
    text = b'source\r\n' * 260
    put(disk, 'SUB/WORK.TXT', text)
    put(disk, 'EDIT.SCR', b'2,258d\r\n2i\r\ninserted\r\n\x1a\r\ne\r\n')
    volume = images.boot(folder, disk, [(b'edlin sub\\work.txt<edit.scr>log', b'')], port)
    start = struct.unpack_from('<H', volume, 14)[0] * 512
    stride = struct.unpack_from('<H', volume, 22)[0] * 512
    if volume[start:start+stride] != volume[start+stride:start+2*stride]:
        raise RuntimeError(f'{port} EDLIN changed the FAT mirrors differently')
    disk.write_bytes(volume)
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    expected = b'source\r\ninserted\r\nsource\r\nsource\r\n'
    images.boot(folder, disk, [(b'type sub\\work.txt', expected)], port)
    for name, data in [('WORK.BAK', text), ('WORK.TXT', expected + b'\x1a')]:
        if subprocess.check_output(['mtype', '-i', disk, '::SUB/' + name]) != data:
            raise RuntimeError(f'{port} bad EDLIN bytes in {name}')


def storage_limits(folder, port):
    # on a 1.44 mib fat12 disk the old backup holds one cluster. the
    # replacement needs three, so even reclaiming it cannot finish the save.
    disk = folder / 'full.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', '12',
                    '-s', '1', disk, '1440'], check=True, stdout=subprocess.DEVNULL)
    files = {'AUTOEXEC.BAT': b'@ECHO Startup\r\n', 'WORK.TXT': b'abc\r\n' * 250,
             'WORK.BAK': b'old', 'ED.SCR': b'2d\r\ne\r\n', 'BIG.TXT': b'x' * 65533}
    for name, data in files.items():
        put(disk, name, data)
    used = sum((len(data) + 511) // 512 for data in files.values())
    put(disk, 'FILLER.DAT', bytes((2847 - used) * 512))
    before = disk.read_bytes()
    failed = (b'if errorlevel 255 echo matched', b'matched\r\n')
    cases = [(b'edlin work.txt<ed.scr',
              b'End of input file\r\n*2d\r\n*e\r\nDisk full. Edits lost.\r\n'), failed,
             (b'edlin big.txt<ed.scr', b'Insufficient memory\r\n'), failed]
    if images.boot(folder, disk, cases, port) != before:
        raise RuntimeError(f'{port} changed a full disk or oversized input')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        sessions(Path(work))
    for variant in reference.PORTS:
        for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
            with tempfile.TemporaryDirectory() as work:
                layout(Path(work), variant, *geometry)
        with tempfile.TemporaryDirectory() as work:
            storage_limits(Path(work), variant)
        print(f'{variant} EDLIN passed storage limits and reboots on three FAT layouts')
