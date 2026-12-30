"""compare command/tfor argument parsing, expansion and stream lifetime."""

from pathlib import Path
import subprocess
import tempfile

from chkdsk import put
from copy_file import LAYOUTS, prepare
import images
import reference
from system import screen

# an explicit redirection is kept verbatim. each other command appends
# to a numbered capture, so all iterations are observable.
GROUPS = (
    ('for', 'for x', 'for %%i', 'for %%i in', 'for %%i in (one two)', 'for %%i in (one) do',
     'for %%i in () do echo %%i', 'for %%i in (a b) do for %%j in (j k) do echo %%i %%j',
     'for %%x in (a) do bad'),
    ('for %%i in(1 2) do echo %%i', 'for %%i in (1 2)do echo %%i', 'for %%i in(1 2)do echo %%i',
     'for %%i in (1 2) do.echo %%i', 'for %%i in (1 2) do echo %%i=%%I',
     'for %%i in (1 2) do @echo %%i', 'for %%i in (q z) do echo.%%i', 'for %%i in (a b) do echo %%i  '),
    ('for %%1 in (a b) do echo %%1', 'for %%! in (a b) do echo %%!', 'for %%%% in (a b) do echo %%%%',
     'for %%@ in (a b) do echo %%@', 'for %%II in (a b) do echo %%II', 'for %%# in (a b) do echo %%#',
     'for %%. in (a b) do echo %%.', 'for %%a in (first second) do echo [%%a]-[%%A]'),
    ('for %%i in (a,b;c=d e) do echo %%i', 'for %%i in (   ) do echo %%i',
     'for %%i in (a,b,c,,;) do echo [%%i]', 'for %%i in (a((x y) do echo %%i',
     'for %%i in ("first last" a) do echo %%i', 'for %%i in ("a,b" e=f=g) do echo %%i',
     'for %%i in (a/b/c x:y) do echo %%i'),
    ('for %%i in (1 2) do echo %%i>>f0.out', 'for %%i in (a b) do if %%i==a echo %%i>>f1.out',
     'for %%i in (a b) do if not %%i==b echo %%i>>f2.out',
     'for %%i in (1 2 3) do if not %%i==2 echo %%i>>f3.out',
     'for %%i in (1 2) do if errorlevel 7 echo %%i>>f4.out', 'for %%i in (x y) do bad>>f5.out',
     'for %%i in () do echo %%i>>f6.out', 'for %%i in (missing.*) do echo %%i>>f7.out'),

    # ambiguous names, drive prefixes and the current directory.
    (r'for %%i in (box\*) do echo [%%i]', r'for %%i in (box\*.*) do echo [%%i]',
     r'for %%i in (box\?.txt) do echo [%%i]', r'for %%i in (box\*.t) do echo [%%i]',
     r'for %%i in (box\*.txt) do echo [%%i]', r'for %%i in (box\*.* after) do echo [%%i]',
     r'for %%i in (bOx\?*.*) do echo [%%i]', r'for %%i in (box\????.*) do echo [%%i]',
     r'for %%i in (box\z*.t*) do echo [%%i]'),
    (r'for %%i in (box\sub\..\*.txt) do echo [%%i]', r'for %%i in (a:box\*.txt) do echo [%%i]',
     r'for %%i in (A:\BOX\*.TXT) do echo [%%i]', r'for %%i in (\box\*.txt) do echo [%%i]',
     r'for %%i in (.\box\*.txt) do echo [%%i]', r'for %%i in (box\.\*.txt) do echo [%%i]',
     r'for %%i in (.\box\sub\*.xxx abc) do echo [%%i]', r'for %%i in (x:box\*.txt next) do echo [%%i]',
     r'for %%i in (missing\*.* top) do echo [%%i]'),
    ('for %%i in (one one TWo,Three;fOUr=five) do echo [%%i]',
     'for %%i in ("one two" "a,b") do echo [%%i]', 'for %%i in (one,two,three) do echo [%%i]',
     'for %%i in (*.txt) do echo [%%i]', 'for %%i in (*.missing) do echo [%%i]',
     r'for %%i in (box\* box\*.*) do echo [%%i]', 'for %%i in (+ +++ - aa+bb *.bin) do echo [%%i]',
     'for %%i in (a( b c) do echo [%%i]', 'for %%i in (/? a+b "" A:B) do echo [%%i]'),
    ('for %%i in (A B) do echo %%i>%%i.txt', r'for %%i in (box\*.txt) do echo %%i>>all.txt',
     r'for %%i in (box\*.txt) do copy %%i', r'for %%i in (box\*.txt) do ren %%i *.bak',
     r'for %%i in (box\*.bak) do del %%i'),
    ('for %%q,in (one two) do echo %%q', 'for %%q in,(a b) do echo %%q',
     'for %%q in (x y) ,do echo %%q', 'for %%q in (a b) do,echo %%q', 'for %%q in (a b)do,echo %%q',
     'for %%q IN (1 2) Do echo %%q', 'for %%q in (a b) do=echo %%q', 'for %%q in (a b) do;echo %%q'),

    # token boundaries, empty lists and conditional bodies.
    ('for %%i in ()', 'for %%i in( )', 'for %%i in () xxx echo %%i', 'for %%i in ()do echo %%i',
     'for %%i in ( )do echo %%i', 'for %%i in (a)b c) do echo %%i', 'for %%i in (a)b c ) do echo %%i',
     'for %%i in ((a b)) do echo %%i', 'for %%i in (((a)(b)(c))) do echo %%i'),
    ('for %%i in (one;two,three/four) do echo [%%i]', 'for %%i in (a/ bc/def) do echo [%%i]',
     'for %%i in (/q /c) do echo [%%i]', r'for %%i in (aa\bb /a cc/dd ee+ff) do echo [%%i]',
     'for %%i in (/ abc/+ /a/b foo:bar) do echo [%%i]', 'for %%i in (a/b?/c) do echo [%%i]',
     'for %%i in (a//b) do echo [%%i]'),
    ('for %%i;in;(a b);do;echo [%%i]', 'for %%i=in=(a b)=do=echo [%%i]',
     'for %%i/in/(a b)/do/echo [%%i]', 'for %%iin (a b) do echo %%i',
     'for %%i= IN = (a b) = DO = echo [%%i]', 'for %%i in (a b) do==echo [%%i]',
     'for %%i in (a b) do    echo [%%i]'),
    ('for %%i in (a b c) do if exist a.txt echo ok-%%i',
     'for %%i in (b a c a) do if %%i==a echo eq-%%i',
     'for %%i in (a b a c) do if not %%i==b echo noteq-%%i',
     'for %%i in (a b c) do if not exist bad echo miss-%%i',
     'for %%i in (1 2 3) do if errorlevel 8 echo high-%%i'),
    ('for %%i in (a b c) do if not %%i==z echo %%i>f0.out',
     'for %%i in (a b c) do if %%i==b echo %%i>f1.out',
     'for %%i in (a b c) do if errorlevel 7 echo %%i>f2.out',
     'for %%i in (a b c) do if %%i==a echo %%i>f3.out',
     'for %%i in (a b c) do if %%i==c echo %%i>f4.out'),
    ('for %%i in () do for %%j in (a b) do echo %%j',
     'for %%i in (missing.*) do for %%j in (a b) do echo %%j', 'for %%i in (abc) do for',
     'for %%i in (zzz) do echo %%i', 'for %%a in (a b) do echo %%a>>nul',
     'for %%a in (a b) do echo %%a>>con'),
    ('for %%i in (a b) do echo [%%i]>>f0.out', 'for %%i in (c d) do echo [%%i]>>f0.out',
     'for %%i in (a b c) do if not %%i==z echo %%i>>nul',
     'for %%i in (a b c) do if %%i==b echo %%i>>con',
     'for %%i in (a b c) do if not %%i==a echo %%i>>f4.out'),
    ('for %%i in (a b) do echo a/"%%i"', 'for %%i in (a b c) do echo %%i-%%i-%%i',
     'for %%i in (a b) do echo %%i %%i %%i', 'for %%i in (a b) do rem hi', 'for %%i in (a b) do %%i'),
    ('for %%i in (/% /+ /? /- /*) do echo [%%i]', 'for %%i in (/a /z /abc /?a) do echo [%%i]',
     'for %%i in (a/) do echo [%%i]', 'for %%i in (a//) do echo [%%i]'),
    ('for %%i in (a)b) do echo [%%i]', 'for %%i in (a)z) do echo [%%i]',
     'for %%i in ()test) do echo [%%i]', 'for %%i in ( ) echo [%%i]', 'for %%i in ( a  )do echo [%%i]',
     'for %%i in (a b)do echo [%%i]', 'for %%i in (a),do echo [%%i]', 'for %%i in(a)do echo [%%i]'),
    ('for %%i in (a b) do echo %%i|more>f0.out', 'for %%i in (a b) do echo %%i|more>>f1.out',
     'for %%i in (a b) do if not %%i==b echo %%i|more>>f2.out',
     'for %%i in (a b c) do if exist a.txt echo %%i|more>>f3.out'),
    ('for %%i in (a b) do echo.%%i', 'for %%i in (a b) do @echo %%i', 'for %%i in (a b) do :hi',
     'for %%i in (a b) do for %%j in (nothing) do echo %%j',
     'for %%i in (x y) do if exist a.txt for %%j in (a) do echo %%j'),
    ('for %%i in (aa) do=echo %%i', 'for %%i in (aa) do,echo %%i', 'for %%i in (aa) do echo,%%i',
     'for %%i in (aa) do  echo %%i', 'for %%i in (aa) do=echo=%%i', 'for %%i in (aa) do echo %%i'),

    # unmatched percent signs and stream lifetime.
    ('echo one% two', 'echo one%t ', 'echo one%', 'echo %foo.bar', 'echo 100% done', 'echo one%%two',
     'echo %z %a', 'echo %z %%i'),
    ('for %%i in (one two) do echo %%i<a.txt', 'for %%i in (a b) do find "Alpha"<a.txt',
     'for %%i in (one two) do echo %%i<missing', 'for %%i in (a b) do if not %%i==a echo %%i<a.txt',
     'for %%i in (a b) do echo %%i<b.bin>foo'),
    ('for %%i in (a b) do type a.txt>>f0.out', 'for %%i in (c d) do type b.bin>>f0.out',
     'for %%i in (a b) do type a.txt>f2.out', 'for %%i in () do echo %%i>f2.out'),
    ('for %%i in (a b) do echo %%i>f0.out', 'for %%i in (x y) do if not exist nothing echo %%i>>f0.out',
     'for %%i in (a b) do echo %%i>f2.out', 'for %%i in (c d) do if exist empty echo %%i>f2.out'),
    ('for %%i in (x y) do echo %%i>>t.txt', 'for %%i in (box .) do cd %%i>>t.txt', 'cd ..',
     'for %%i in (box .) do cd %%i>>t2.txt', 'cd ..', 'cd'),
    ('for %%i in (a b) do echo %%i>>f1.out', 'for %%i in (a b) do type a.txt>>f2.out',
     'for %%i in (a b) do echo %%i>>f3.out', 'for %%i in (x y) do copy b.bin %%i>>f4.out'),
    ('for %%x in (aa bb) do echo %%x>%%x.l', r'for %%x in (box\*.txt) do copy %%x box\sub>>all',
     r'for %%x in (box\sub\*.txt) do rename %%x *.bak>>ren',
     r'for %%x in (box\sub\*.bak) do del %%x>>gone'),
)

GUEST = ('for %%i in (one two three) do greet %%i', 'for %%i in (a b) do greet %%i>f1.out',
         'for %%i in (1 2 3) do greet %%i>>f2.out', 'for %%i in (x y) do greet %%i>>nul',
         'for %%i in (x y z) do if exist a.txt greet %%i>>f4.out')
FILES = (r'for %%i in (box\*.txt) do copy %%i box\sub',
         r'for %%i in (box\sub\*.txt) do ren %%i *.bak',
         r'for %%i in (box\sub\*.bak) do echo [%%i]',
         r'for %%i in (box\*.txt) do echo %%i',
         'for %%i in (a b c) do if not %%i==a echo %%i',
         'for %%i in (a b c) do echo %%i>f5.out')


def compare(commands, layout=None):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'source.img'
        prepare(disk, (), layout)
        if commands == GUEST:
            greet = folder / 'GREET.COM'
            subprocess.run(['nasm', '-f', 'bin', images.ROOT / 'user_programs/greet.asm',
                            '-o', greet], check=True)
            put(disk, greet.name, greet.read_bytes())
        lines = ['@echo off', 'code.com', 'echo begin']
        for i, cmd in enumerate(commands):
            command = cmd if '>' in cmd else f'{cmd}>>\\f{i}.out'
            lines.extend([f'echo {i}', command, f'if errorlevel 8 echo high {i}',
                          f'if not errorlevel 7 echo low {i}'])
        put(disk, 'AUTOEXEC.BAT', '\r\n'.join([*lines, 'echo commands complete', '']).encode())
        variants = reference.PORTS if layout else ('reference', *reference.PORTS)
        expected = None
        for variant in variants:
            tree = reference.boot(folder, disk, variant)
            rows = screen(folder)
            output = rows[rows.index(b'begin')+1:-2]
            if expected is not None:
                assert output == expected[0], (variant, commands, expected[0], output)
                changes = list(reference.differences(variant, expected[1], tree))
                assert not changes, (commands, changes)
            expected = output, tree
            if commands == GUEST:
                assert tree['F0.OUT'] == b'Hello, one\r\nHello, two\r\nHello, three\r\n'
                assert tree['F1.OUT'] == b'Hello, b\r\n'
                assert tree['F2.OUT'] == b'Hello, 1\r\nHello, 2\r\nHello, 3\r\n'
                assert tree['F4.OUT'] == b'Hello, x\r\n'
                assert output[-3:] == [b'Hello, y', b'Hello, z', b'low 4']
            if commands == FILES:
                assert tree['BOX/SUB/Z.BAK'] == b'xxx' and tree['BOX/SUB/X.BAK'] == b'x'*1000
                assert tree['F2.OUT'] == b'[box\\sub\\Z.BAK]\r\n[box\\sub\\X.BAK]\r\n'
                assert tree['F3.OUT'] == b'box\\Z.TXT\r\nbox\\X.TXT\r\n'
                assert tree['F4.OUT'] == b'b\r\n' and tree['F5.OUT'] == b'c\r\n'
                assert output == [b'0', b'1', b'2', b'3', b'4', b'c', b'5']
        print(variants, 'matched', len(commands), 'FOR commands', layout or 'on the original disk')


if __name__ == '__main__':
    if reference.REFERENCE.is_file():
        for group in (GUEST, FILES, *GROUPS):
            compare(group)
    else:
        print('original FOR comparisons skipped because the archive is absent')
    for layout in LAYOUTS:
        compare(GUEST, layout)
        compare(FILES, layout)
