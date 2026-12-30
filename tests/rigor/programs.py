"""compare the original dos utilities and child processes on the same volume"""

from pathlib import Path
import subprocess
import tempfile

import reference
from images import client_bytes, client_file

COMMANDS = r'''@echo off
a:\hello>drive.out
process>exec.txt
tables>jobs.txt
small.exe>small.txt
services>checks.txt
high.exe>high.txt
bindings>first.txt
cooked<keys.txt>cooked.txt
type keys.txt|cooked>cc.txt
drives>drives.txt
bios>bios.txt
find.exe "Line" data.txt>found.txt
find.exe /c "Line"<data.txt>count.txt
sort.exe<data.txt>sort.txt
type data.txt|find.exe "Line"|sort.exe /r>pipe.txt
echo begin>batch.txt
call nested first second
echo end>>batch.txt
if "alpha"=="alpha" echo identical>>batch.txt
if not A==a echo case>>batch.txt
for %%a in (one two three) do echo %%a>>batch.txt
set>env.txt
path>nop.txt
path=\none;\bin
path>dirs.out
path ;
set>env2.txt
for %%a in (a b,c;d=e) do echo %%a>each.out
for %%a in (a b,c;d=e) do echo %%a>>all.out
for %%a in (a b) do if not %%a==b echo %%a>if.out
for %%i in (1 2 3) do if not %%i==2 echo %%i>>if2.out
for %%a in (one two) do echo %%a|find "o">last.out
for %%a in (one two) do echo %%a|find "o">>both.out
for %%a in (one two) do echo %%a|find "x">>no.out
for %%a in (one two) do echo %%a|find /c "o">>cnt.out
for %%a in (one two) do echo %%a|more>pag.out
for %%a in (one two) do echo %%a|find /c "o">%%a.out
echo hi>skip.out | find "i">sent.out
md child
echo first>child\one.txt
echo second>child\two.txt
for %%i in (child\*.txt) do echo %%i>>wild.out
if exist *.txt echo wildcard>>batch.txt
if not exist child\*.bin echo missing>>batch.txt
cd child
truename ..\data.txt>path.txt
cd ..
tree.com>dirs.txt
echo commands complete
'''


def exercise(folder):
    disk = folder / 'programs.img'
    reference.prepare(disk)
    files = {'AUTOEXEC.BAT': COMMANDS.replace('\n', '\r\n').encode(),
             'NESTED.BAT': b'@echo child %1>>batch.txt\r\nshift\r\necho child %1>>batch.txt\r\n',
             'CONFIG.SYS': b'FILES=80\r\nBUFFERS=40\r\n',
             'KEYS.TXT': b'a\tb\r\nxy\r\n', 'ABC.TXT': b'ABC', 'DATA.TXT': b'Line B\r\nLine A\r\nOther\r\n',
             }
    for name in ('services', 'process', 'drives', 'bios', 'bindings', 'high', 'small', 'tables', 'cooked'):
        files[client_file(name).upper()] = client_bytes(name)
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    expected = reference.boot(folder, disk, 'reference')
    for port in reference.PORTS:
        actual = reference.boot(folder, disk, port)
        errors = list(reference.differences(port, expected, actual))
        if errors:
            raise SystemExit('\n'.join(errors))
    for capture in ('COOKED.TXT', 'CC.TXT'):
        if expected.get(capture) != b'a       b\rxy\r\nok      done\r\n':
            raise RuntimeError(f'unexpected buffered input in {capture} {expected.get(capture)!r}')
    if expected.get('JOBS.TXT') != b'Jobs passed\r\n' or expected.get('SMALL.TXT') != b'Maximum passed\r\n':
        raise RuntimeError('the reference failed to resize the table or cap the image')
    if expected.get('CHECKS.TXT') != b'Services passed\r\n':
        raise RuntimeError('the reference failed the services client')
    if expected.get('HIGH.TXT') != b'Relocation passed\r\n':
        raise RuntimeError('the reference failed to relocate the high image')
    if expected.get('FIRST.TXT') != b'First\r\n' or expected.get('SECOND.TXT') != b'Second!\r\n':
        raise RuntimeError('the reference failed the bindings client')
    if expected.get('BIOS.TXT') != b'BIOS passed\r\n':
        raise RuntimeError('the reference failed the bios client')
    if expected.get('DRIVES.TXT') != b'Drive passed\r\n':
        raise RuntimeError('the reference failed the drive client')
    if expected.get('EXEC.TXT') != b'Process passed\r\n' or expected.get('PIPE.TXT') != b'Line B\r\nLine A\r\n':
        raise RuntimeError('the reference failed to execute the programs')
    print(f'both ports match MS-DOS on {len(COMMANDS.splitlines())} batch lines and {len(expected)} paths')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
