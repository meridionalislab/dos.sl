"""check assembly commands against independent fat tools and the serial transcript"""

from pathlib import Path
import subprocess
import tempfile

import asm_commit
import asm_filters
from images import ROOT, boot, client_bytes, client_file

SEED = bytes(range(256)) * 684 + b'end'
COPIED = b'        1 File(s) copied\r\n'
BAD_RD = b'Invalid path, not directory,\r\nor directory not empty\r\n'
BAD_DIR = b'Invalid directory\r\n'
SELF = b'File cannot be copied onto itself\r\n        0 File(s) copied\r\n'


def run(folder, disk, cases, variant='assembly'):
    original = disk.read_bytes()
    volume = boot(folder, disk, cases, variant)
    if disk.read_bytes() != original:
        raise RuntimeError('the module changed')
    return volume


def make_disk(folder, width, size, sectors):
    disk = folder / 'volume.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(width),
                    '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    for name, content in [('AUTOEXEC.BAT', b'@ECHO Startup\r\n'), ('SEED.BIN', SEED),
                          ('EMPTY.DAT', b'')]:
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=content, check=True)
    return disk


def check_files(disk, expected):
    volume = disk.read_bytes()
    table = int.from_bytes(volume[14:16], 'little') * 512
    stride = int.from_bytes(volume[22:24], 'little') * 512
    if volume[table:table + stride] != volume[table + stride:table + 2 * stride]:
        raise RuntimeError('mirrors differ')
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    for name, content in expected.items():
        data = subprocess.check_output(['mtype', '-i', disk, '::' + name])
        if data != content:
            raise RuntimeError(f'wrong data in {name}')


def exercise(folder, width, size, sectors):
    disk = make_disk(folder, width, size, sectors)
    cases = [
        (b'md test', b''), (b'mkdir test', b'Directory already exists\r\n'), (b'cd test', b''),
        (b'cd', b'A:\\TEST\r\n'), (b'md lower', b''), (b'chdir lower', b''),
        (b'cd', b'A:\\TEST\\LOWER\r\n'), (b'rd ..\\lower', b'Attempt to remove current directory - ..\\LOWER\r\n'),
        (b'echo subdirectory>n.txt', b''), (b'cd..', b''),
        (b'echo written>>lower\\n.txt', b''),
        (b'type lower\\n.txt', b'subdirectory\r\nwritten\r\n'),
        (b'truename lower\\..\\file.bin', b'\r\nA:\\TEST\\FILE.BIN\r\n'),
        (b'cd bad', BAD_DIR), (b'cd', b'A:\\TEST\r\n'),
        (b'cd\\', b''), (b'rd test\\lower', BAD_RD),
        (b'del test\\lower\\n.txt', b''), (b'rmdir test\\lower', b''),
        (b'copy seed.bin test\\out.bin', COPIED),
        (b'copy test\\out.bin test\\out.bin', SELF),
        (b'copy empty.dat empty.out>copy.txt', b''), (b'type empty.out', b'File not found - EMPTY.OUT\r\n'),
        (b'echo overwritten>test\\out.bin', b''), (b'type test\\out.bin', b'overwritten\r\n'),
        (b'copy seed.bin test\\out.bin', COPIED),
        # a bare ren target stays in the source directory.
        (b'ren test\\out.bin moved.bin', b''), (b'rd test', BAD_RD),
        (b'copy test\\moved.bin moved.bin', COPIED),
        (b'del test\\moved.bin', b''), (b'rd test', b''),
        (b'md wide', b''), (b'cd wide', b''),
    ]
    # force at least one additional directory cluster and reuse a deleted slot
    files = {f'wide/{i}.txt': f'value{i}\r\n'.encode() for i in range(sectors * 16)}
    cases.extend((f'echo value{i}>{i}.txt'.encode(), b'') for i in range(len(files)))
    cases.extend([(b'del 2.txt', b''), (b'echo reuse>2.txt', b''),
                  (b'copy a:\\moved.bin save.bin', COPIED), (b'cd ..', b''),
                  (b'rd wide', BAD_RD)])
    disk.write_bytes(run(folder, disk, cases))
    files['wide/2.txt'] = b'reuse\r\n'
    files.update({'COPY.TXT': b'        0 File(s) copied\r\n', 'SEED.BIN': SEED,
                  'MOVED.BIN': SEED, 'wide/SAVE.BIN': SEED})
    check_files(disk, files)
    print(f'assembly passed {len(cases)} commands on FAT{width} with {sectors} sectors per cluster')


def launch(name, shrink=True):
    # release memory then execute the named child with a blank parameter block
    # return the loader error or the child status to the command processor
    resize = bytes.fromhex('bb 00 01 b4 4a cd 21') if shrink else b''
    code = resize + bytes.fromhex('ba 40 01 bb 50 01 b8 00 4b cd 21 72 04 '
                                  'b4 4d cd 21 b4 4c cd 21')
    return code.ljust(64, b'\0') + name.encode().ljust(16, b'\0') + bytes(14)


def shell(folder, variant):
    disk = make_disk(folder, 12, 1440, 1)
    subprocess.run(['mlabel', '-i', disk, '::DOS DISK'], check=True)
    # export the inherited environment followed by the resolved program name
    inherited = b'COMSPEC=A:\\COMMAND.COM\0PATH=\\NONE;\\BIN\0\0\1\0A:\\BIN\\ENV.COM\0'
    dump = (bytes.fromhex('8b 06 2c 00 8e d8 ba 00 00 bb 01 00 b9') +
            len(inherited).to_bytes(2, 'little') + bytes.fromhex('b4 40 cd 21 cd 20'))
    # clear both switches and return the sum of their previous values
    switches = bytes.fromhex('b4 54 cd 21 88 c3 b8 02 33 b2 00 cd 21 '
                             '00 d3 b8 00 2e cd 21 88 d8 b4 4c cd 21')
    # count three calls and reload the result through direct memory operands
    counter = bytes.fromhex('b9 03 00 31 c0 e8 0e 00 e2 fb a3 80 00 31 c0 a1 80 00 b4 4c cd 21 40 c3')
    # copy standard input to standard output seven bytes at a time
    relay = bytes.fromhex('31 db ba 80 01 b9 07 00 b4 3f cd 21 72 0f 09 c0 74 09 '
                          '89 c1 43 b4 40 cd 21 eb e5 cd 20 b8 01 4c cd 21')
    # replace standard input with an open file before using character services
    rebind = bytes.fromhex('ba 40 01 b8 00 3d cd 21 89 c3 31 c9 b4 46 cd 21')
    put = bytes.fromhex('88 c2 b4 02 cd 21')
    read = (rebind + bytes.fromhex('b4 07 cd 21') + put + b'\xcd\x20').ljust(64, b'\0') + b'NR\0'
    # check availability before and after direct and echoed reads
    status = bytes.fromhex('b4 0b cd 21') + put
    direct = bytes.fromhex('b2 ff b4 06 cd 21') + put
    keys = (rebind + status + direct + bytes.fromhex('b4 08 cd 21') + put +
            bytes.fromhex('b4 01 cd 21') + status + b'\xcd\x20').ljust(64, b'\0') + b'NR\0'
    line = (rebind + status + bytes.fromhex('ba 80 01 b4 0a cd 21 b4 07 cd 21') +
            put + b'\xcd\x20').ljust(64, b'\0') + b'NR.TXT\0'
    line = line.ljust(128, b'\0') + b'\x08' + bytes(9)
    # seek through a duplicate then read from the original and the duplicate
    duplicate = bytes.fromhex('b4 45 cd 21 89 c3')
    seek = bytes.fromhex('b8 00 42 31 c9 ba 01 00 cd 21')
    seek_in = (bytes.fromhex('31 db') + duplicate + seek + bytes.fromhex('b4 07 cd 21') + put +
               bytes.fromhex('ba 80 01 b9 01 00 b4 3f cd 21 bb 01 00 b4 40 cd 21 cd 20'))
    # overwrite one character without losing the suffix on either output mode
    seek_out = (bytes.fromhex('bb 01 00 ba 40 01 b9 03 00 b4 40 cd 21') + duplicate + seek +
                bytes.fromhex('b2 21 b4 02 cd 21 cd 20')).ljust(64, b'\0') + b'ABC'
    clients = ('services', 'process', 'high', 'cooked', 'tables', 'small', 'bindings', 'shortcon')
    programs = {
        'RELAY.COM': relay, 'RAW.DAT': bytes(range(256)),
        'OR': b'Old', 'NR': b'New', 'NR.TXT': b'a\tb\r\n',
        'READ.COM': read, 'KEY.COM': keys, 'LINE.COM': line,
        'SEEKIN.COM': seek_in, 'SEEKOUT.COM': seek_out,
        'KEYS.TXT': b'a\tb\r\nxy\r\n',
        'ENV.COM': dump, 'FLAGS.COM': switches, 'BLANK.BAT': b'', 'ABC.TXT': b'ABC',
        'README.TXT': b'Relocated child\r\n',
        'READFILE.EXE': subprocess.check_output(['mtype', '-i', ROOT / 'bin/disk.img', '::READFILE.EXE']),
        'EXEC.COM': launch('READFILE.EXE'), 'TRUNC.EXE': b'MZ', 'BAD.COM': launch('TRUNC.EXE'),
        'LIMIT.COM': launch('READFILE.EXE', shrink=False),
        'NEST.COM': launch('NEXT.COM'), 'NEXT.COM': launch('CODE.COM'),
        'CODE.COM': bytes.fromhex('b8 2a 4c cd 21'), 'COUNT.COM': counter,
        'LOW.COM': launch('SMALL.EXE'),
        'SUB.COM': launch('HIGH.EXE'), 'RETURN.COM': b'\xc3',
        'PARENT.BAT': (b'@echo off\r\nif not exist *.BIN goto bad\r\n'
                       b'if exist *.bin goto matching\r\n:bad\r\necho wrong\r\n'
                       b' :MatchingLabel\r\necho %0 %1 %2\r\nshift\r\n'
                       b'call child one,two;three=four\r\n'
                       b'if %v% == four echo resumed %0 %1\r\necho on\r\n'),
        'CHILD.BAT': (b'@echo %0 %1 %2 %3 %4\r\n@set v=%4\r\n@shift\r\n'
                      b'@echo %0 %1\x1aecho wrong'),
        'CHAIN.BAT': b'@child a b c d\r\n@echo wrong\r\n',
        'MISS.BAT': b'@goto none\r\n@echo wrong\r\n',
        'LIST.BAT': (b'@echo off\r\nfor %%x in (One Two,Three;Four=Five) do echo %%x-%%X>>list.txt\r\n'
                     b'for %%i in (1 2 3) do if not %%i==2 echo %%i>>if.txt\r\necho on\r\n'),
        'PROMPTS.BAT': b'@prompt $p$g\r\necho here\r\n@prompt',
        'RECURSE.BAT': b'@call recurse\r\n@echo unwind',
    }
    for client in clients:
        programs[client_file(client).upper()] = client_bytes(client)
    for name, data in programs.items():
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=data, check=True)
    cases = [
        (b'vol', b'\r\n Volume in drive A is DOS DISK\r\n Volume Serial Number is 1234-ABCD\r\n'),
        (b'vol>volume.txt', b''),
        (b'set', b'PATH=\r\nCOMSPEC=A:\\COMMAND.COM\r\n'),
        (b'md bin', b''),
        (b'ren env.com bin\\env.com', b'Invalid filename or file not found\r\n'),
        (b'copy env.com bin\\env.com', COPIED), (b'del env.com', b''),
        (b'path=\\none;\\bin', b''), (b'path', b'PATH=\\NONE;\\BIN\r\n'),
        (b'env>dump.bin', b''), (b'a:\\env', b'Bad command or file name\r\n'),
        (b'path ;', b''), (b'path>nop.txt', b''),
        (b'env', b'Bad command or file name\r\n'), (b'blank', b''),
        (b'set txt=MixedCase', b''), (b'echo %TXT%-%txt%', b'MixedCase-MixedCase\r\n'),
        (b'set txt=a=b', b'Syntax error\r\n'), (b'set txt=', b''),
        (b'echo a%txt%b', b'ab\r\n'), (b'echo A%%B', b'A%B\r\n'),
        (b'if not exist bad\\file echo absent', b'absent\r\n'),
        (b'if not A==a echo case', b'case\r\n'), (b'if 1==12 echo wrong', b''),
        (b'parent First Second', b'parent First Second\r\nchild one two three four\r\n'
                                  b'one two\r\nresumed First Second\r\n'),
        (b'chain', b'child a b c d\r\na b\r\n'), (b'miss', b'Label not found\r\n'),
        (b'prompts', b'A:\\>echo here\r\nhere\r\n'),
        (b'recurse', b'Insufficient memory\r\n' + b'unwind\r\n' * (8 if variant == 'assembly' else 30)),
        # the true branch consumes the redirect on 1. the next match,
        # 3, reaches the console, as checked on dos in for_loop.py.
        (b'list', b'3\r\n'), (b'for %i in (1 2 3) do echo %i>each.txt', b''),
        (b'type each.txt', b'3\r\n'),
        (b'for %i in (first second) do echo %i>bin\\%i.txt', b''),
        (b'type bin\\%%i.txt', b'second\r\n'),
        (b'echo extra>bin\\extra.txt', b''),
        (b'for %i in (bin\\*.txt) do echo %i', b'bin\\%I.TXT\r\nbin\\EXTRA.TXT\r\n'),
        (b'for %i in (bin\\*.txt) do del %i', b''),
        (b'if exist bin\\*.txt echo wrong', b''),
        (b'for %i in (x y) do for %j in (a b) do echo bad', b'FOR cannot be nested\r\n'),
        (b'break on', b''), (b'verify on', b''), (b'flags', b''),
        (b'if errorlevel 2 echo ok', b'ok\r\n'), (b'if not errorlevel 3 echo ok', b'ok\r\n'),
        (b'break', b'BREAK is off\r\n'), (b'verify', b'VERIFY is off\r\n'),
        (b'services', b'Services passed\r\n'), (b'process', b'Process passed\r\n'),
        (b'relay<raw.dat|relay|relay>raw.bin', b''),
        (b'relay>part.bin <keys.txt', b''),
        (b'echo input>same', b''), (b'relay<same>same', b''),
        (b'read<or>read.out', b''), (b'key<or>key.out', b''),
        (b'line<empty.dat>line.out', b''), (b'seekin<or>seekin.out', b''),
        (b'seekout>seekout.out', b''), (b'echo hi>seekapp.out', b''),
        (b'seekout>>seekapp.out', b''),
        (b'echo ignore>nul', b''), (b'echo hi>con', b'hi\r\n'),
        (b'echo mixed<CoN>>CoN', b'mixed \r\n'),
        (b'for %i in (one two) do echo %i>con', b'one\r\ntwo\r\n'),
        (b'for %i in (one two) do echo %i>>con', b'one\r\ntwo\r\n'),
        (b'for %i in (one two) do echo %i>nul', b''),
        (b'echo original>sample', b''), (b'type sample', b'original\r\n'),
        (b'type sample>sample', b''), (b'if exist spot echo yes>spot', b''),
        (b'if exist extra echo fresh>>extra', b''),
        (b'echo ignore|', b'Syntax error\r\n'), (b'|find "ok"', b'Syntax error\r\n'),
        (b'echo ignore|more<keys.txt', b'Syntax error\r\n'),
        (b'relay<keys.txt<keys.txt', b'Syntax error\r\n'),
        (b'more<absent.txt', b'File not found\r\n'),
        (b'cooked<keys.txt', b'a       b\rxy\r\nok      done\r\n'),
        (b'type keys.txt|cooked', b'a       b\rxy\r\nok      done\r\n'),
        (b'small.exe', b'Maximum passed\r\n'), (b'low', b'Maximum passed\r\n'),
        (b'tables', b'Jobs passed\r\n'), (b'tables>table.out', b''),
        (b'bindings>first.txt', b'Err\r\nCon\r\n'),

        (b'high.exe', b'Relocation passed\r\n'), (b'sub', b'Relocation passed\r\n'),
        (b'count', b''), (b'if errorlevel 3 echo three', b'three\r\n'),
        (b'if errorlevel 4 echo fail', b''), (b'return', b''),
        (b'if errorlevel 1 echo fail', b''),
        (b'exec', b'Relocated child\r\n'), (b'if errorlevel 1 echo fail', b''),
        (b'bad', b''), (b'if errorlevel 11 echo format', b'format\r\n'),
        (b'if errorlevel 12 echo fail', b''), (b'limit', b''),
        (b'if errorlevel 8 echo full', b'full\r\n'), (b'if errorlevel 9 echo fail', b''),
        (b'nest', b''), (b'if errorlevel 42 echo nested', b'nested\r\n'),
        (b'if errorlevel 43 echo fail', b''),
    ]
    disk.write_bytes(run(folder, disk, cases, variant))
    check_files(disk, {'FIRST.TXT': b'First\r\n', 'SECOND.TXT': b'Second!\r\n',
                       'TABLE.OUT': b'Jobs passed\r\n', 'SAME': b'input\r\n',
                       'READ.OUT': b'N', 'KEY.OUT': b'\xffNew\0', 'LINE.OUT': b'\xffa      b\r\n',
                       'SEEKIN.OUT': b'ld', 'SEEKOUT.OUT': b'A!C', 'SEEKAPP.OUT': b'h!\r\nABC',
                       'SAMPLE': b'', 'SPOT': b'yes\r\n', 'EXTRA': b'fresh\r\n',
                       'RAW.BIN': bytes(range(256)), 'PART.BIN': b'a\tb\r\nxy\r\n',
                       'VOLUME.TXT': (b'\r\n Volume in drive A is DOS DISK   \r\n'
                                       b' Volume Serial Number is 1234-ABCD\r\n'),
                       'DUMP.BIN': inherited, 'NOP.TXT': b'No Path\r\n\r\n', 'RESULT.DAT': b'ABCD',
                       'LIST.TXT': b'One-%X\r\nTwo-%X\r\nThree-%X\r\nFour-%X\r\nFive-%X\r\n',
                       'IF.TXT': b'1\r\n'})
    names = subprocess.check_output(['mdir', '-b', '-i', disk, '::']).splitlines()
    if b'::/CON' in names or b'::/NUL' in names:
        raise RuntimeError(f'{variant} created a disk file for a character device')
    if variant == 'assembly':
        asm_filters.interactive(disk)
    print(f'{variant} passed {len(cases)} environment and process commands')


if __name__ == '__main__':
    subprocess.run(['scripts/build.sh', 'assembly'], cwd=ROOT, check=True)
    for variant in ('native', 'assembly'):
        with tempfile.TemporaryDirectory(prefix='shell-') as name:
            shell(Path(name), variant)
    with tempfile.TemporaryDirectory(prefix='filters-') as name:
        asm_filters.exercise(Path(name))
    for variant in ('native', 'assembly'):
        with tempfile.TemporaryDirectory(prefix='ata-') as name:
            asm_commit.exercise(Path(name), variant)
    for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
        with tempfile.TemporaryDirectory(prefix='asm-') as name:
            exercise(Path(name), *geometry)
