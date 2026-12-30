"""compare debug keyboard and file sessions, saved programs and guest registers."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import time

import images
import reference
from console import monitor
from dos_services import client


DATA = bytes(range(16)) + b'Hello, world!!\0\x7f\x80\xfe\xff'
SESSIONS = (
    ('', ['h 1234 1', 'h10,20', 'hffff ffff', 'h1', '?', 'q']),
    ('', ['e100 0,1,2,"CDE",20,7e,7f,80,81,fe,ff,61', 'd100 lE', 'd102 l3', 'd109 10a',
          's100 lE 1', 'q']),
    ('', ['f 100 l10 2a 2b', 'e108 "Abc"', 'm100 l4 110', 'c 100 l4 101', 'c 100 l4 110',
          's100 l10 2b 2a', 'q']),
    ('', ['e ds:100 00 01 02 03', 'd ds:100 l4', 'm ds:100 l4 es:104', 'd 100 l8', 'q']),
    ('', ['e100 1 2 3', 'e100', '42 43 44', 'd100 l3', 'q']),
    ('', ['e 100 01,2,"A""B",27', 'd100 l6', 'd100 101', 's100 l4 1 2', 'z', 'q']),
    ('', ['f100 l20 01,02,03', 'm100 10f 101', 'd100 l20', 'c100 l10 110', 's100 l10 1 2', 'q']),
    ('', ['d12345', 'h 12345 2', 'h x', 'h1 2 3', 'rxx', 'd z', 'c100', 'm100 101',
          'f100 l4', 's100 l4', 'd110 100', 'dfff0 l20', 'q']),
    ('', ['h', 'h1', 'h1 1 4', 'x', 'rx', 'rxz', 'rfoo', 'r ax', '10000', 'r ax', 'abcd',
          'rax', '', 'rip', '104', 'rf', '', 'q']),
    ('', ['rf', 'ov dn di ng zr ac pe cy', 'rf', '', 'q']),
    ('', ['e100 90', 'r', 'r a', 'rax 12', 'r s', 'rsp', '', 'r ip', '', 'r fl', '', 'q']),
    ('', ['n new.bin', 'w', 'e100 01,02,03', 'rcx', '0003', 'w', 'e100 0 0 0', 'l', 'd100 l3',
          'rcx', '', 'n a.exe', 'w', 'n a.hex', 'w', 'q']),
    (' data.bin', ['rcx', '', 'l 500', 'rcx', '', 'd 500 l7', 'n test.bin', 'w500', 'q']),
    (' run.com', ['u100 l10', 'r', 'g=100 108', 'r', 't2', 'g', 'rax', '', 'rip', '', 'q']),
    ('', ['a100', 'mov ax,1234', 'mov bx,3', 'add ax,bx', 'inc ax', 'dec bx', 'nop',
          'mov ax,4c00', 'int 21', '', 'u100 l10', 'n new.com', 'rcx', '10', 'w', 'q']),
    (' new.com', ['r', 'g=100 108', 't2', 'g', 'q']),
    ('', ['a100', 'mov ax,3', 'call 109', 'nop', 'int 20', 'inc ax', 'ret', '', 'u100 lB',
          't=100', 'p', 'g', 'q']),
    ('', ['a 100', 'mov dx,109', 'mov ah,9', 'int 21', 'int 20', 'db "hello$"', '', 'g=100', 'q']),
    ('', ['e100 b4 02 b2 41 cd 21 cd 20', 'g=100', 'q']),
    ('', ['a 200', 'db 01,02,"Hi"', 'dw 1234,4567', 'mov ah,4c', 'mov al,02', 'xor ax,ax',
          'sub ax,bx', 'ret', '', 'd200 l11', 'u208 l9', 'q']),
    ('', ['a100', 'foo', 'mov xx,3', 'mov ax,xyz', 'inc cx', 'mov al,100', '', 'q']),
    ('', ['a100', 'nop', 'inc al', 'dec ah', 'mov dx,ax', 'add ax,5', 'sub bx,1', 'cmp ax,bx',
          'ret', '', 'u100 l10', 'q']),
    ('', ['e100 8b 07 8a 27 89 03 88 07 a1 00 02 a2 12 02 8b 1e 23 01 8b 46 fe', 'r',
          'u100 l15', 'q']),
    ('', ['a 100', 'mov ax,[200]', 'mov [200],al', 'add [101],bx', 'mov ax,[bx]', 'inc ax',
          'mov [bx+si],ax', 'mov al,[bp]', 'mov dh,[si]', '', 'u100 l14', 'q']),
    ('', ['a 100', 'jz 123', 'je 123', 'jnc 123', 'jnb 123', 'jc 123', 'jb 123', 'jbe 123',
          'jna 123', 'loopz 123', 'loope 123', 'loopne 123', 'loopnz 123', '', 'u100 l18', 'q']),
    ('', ['e100 cc 90 cd 20', 'g=100', 'r', 'q']),
    ('', ['e100 b8 00 00 40 05 ff ff 90', 't=100 3', 'q']),
    ('', ['f100 "X"', 'd100 l4', 'd17c l4', 's100 "XX"', 'q']),
    ('', ['e fffb 1 2 3 4 5', 'dfffb', 'q']),
    ('', ['e fffb 90 40 4b 52 5a', 'ufffb', 'q']),
    ('', ['f100 l0 42 21', 'd100 l4', 'd 0 l4', 'd fff8 l8', 'q']),
    ('', ['e100 10 20 30 40', 'e100', 'A b-cc', 'd100 l4', 'q']),
    ('', ['f100 l10 21', 'e100', '1 2 3 4 5 6 7 8 9', 'd100 l10', 'q']),
    ('', ['e100 01,2,"A"', 'e100', '42\b1', 'd100 l3', 'q']),
    ('', ['e100 000', 'e101 100', 'e102 ffff', 'e103 1234', 'e104 50', 'q']),
    ('', ['rf', 'cy', 'r pc', '', 'r pc', '1234', 'r ip', '', 'r pc', '', 'rf', '', 'q']),
    ('', ['e200 34 12', 'a 100', 'mov ax,200', 'mov bx,100', 'mov [bx+100],ax', 'mov cx,[200]', 'inc cx',
          'mov al,[200]', 'nop', 'int 20', '', 'u100 l12', 't=100 5', 'q']),
    ('', ['a100', 'mov ax,2', 'inc ax', 'dec al', 'push ax', 'pop bx', 'nop', 'int 20', '',
           't=100 5', 'g', 'q']),
    ('', ['l', 'w', 'n', 'n foo.com', 'l', 'rcx', '', 'q']),
    (' missing.dat', ['h1 1', 'q']),
    (' lock.bin', ['e100 41 42 43', 'rcx', '3', 'w', 'q']),
)


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def lines(commands):
    return ('\r\n'.join(commands) + '\r\n').encode('ascii')


def prepare(folder, disk):
    program = client(folder, 'debug')
    put(disk, 'RUN.COM', program)
    put(disk, 'DATA.BIN', DATA)
    put(disk, 'LOCK.BIN', b'keep')
    subprocess.run(['mattrib', '-i', disk, '+r', '::LOCK.BIN'], check=True)
    batch = ['@echo off', 'echo DEBUG diagnostics']
    for i, (tail, commands) in enumerate(SESSIONS):
        put(disk, f'T{i}.IN', lines(commands))
        batch += [f'debug{tail}<t{i}.in>t{i}.out', f'if errorlevel 1 echo {i}>>wrong']
    batch += ['echo q|debug>pipe.out', 'if errorlevel 1 echo pipe>>wrong',
              'new.com', 'if errorlevel 1 echo new>>wrong', 'echo keyboard', 'debug>keys.out',
              'if errorlevel 1 echo keys>>wrong', 'echo commands complete']
    put(disk, 'AUTOEXEC.BAT', lines(batch))
    return program


def keyboard():
    sent = False

    def send(channel, rows):
        nonlocal sent
        if sent or b'keyboard' not in rows:
            return
        time.sleep(0.2)
        for key in ('h', '1', 'spc', '2', 'ret', 'q', 'ret'):
            monitor(channel, 'send-key', keys=[dict(type='qcode', data=key)], **{'hold-time': 30})
            time.sleep(0.09)
        sent = True

    return send


def session(variant):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'input.img'
        original = variant == 'reference'
        shutil.copyfile(reference.REFERENCE if original else images.ROOT / 'bin/disk.img', disk)
        program = prepare(folder, disk)
        files = reference.boot(folder, disk, variant, feed=keyboard())
        if ('DEBUG.COM' in files) != original or files.get('WRONG') or 'A.HEX' in files or 'A.EXE' in files:
            raise RuntimeError(f'{variant} unexpected files or return codes {files.get("WRONG")!r}')
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, 2000, 80)]
        messages = [b'DEBUG diagnostics', *([b'File not found'] * 3), b'keyboard', b'commands complete', b'A>']
        if [row for row in rows if row][-len(messages):] != messages:
            raise RuntimeError(f'{variant} unexpected diagnostics {rows!r}')
        check = {'LOCK.BIN': b'keep', 'PIPE.OUT': b'-q\r\r\n',
                 'RUN.COM': program, 'NEW.COM': program, 'TEST.BIN': DATA, 'DATA.BIN': DATA,
                 'NEW.BIN': b'\x01\x02\x03', 'KEYS.OUT': b'-h1 2\r\r\n0003  FFFF\r\n-q\r\r\n'}
        for name, value in check.items():
            if files.get(name) != value:
                raise RuntimeError(f'{variant} {name} expected {value!r} got {files.get(name)!r}')
        for i, (tail, _) in enumerate(SESSIONS):
            name = f'T{i}.OUT'
            data = files[name]
            if not data.endswith(b'-q\r\r\n'):
                raise RuntimeError(f'{variant} incomplete {name}')
            # the original allocates a different psp when it loads a com.
            # only compare equivalent segment fields for this fixed boot.
            if original:
                seg = b'1530' if tail.endswith('.com') else b'151B'
                data = re.sub(seg + rb'(?=:|  )', b'1000', data)
            check[name] = data
        for i, marker in ((0, b'1235  1233'), (4, b'42 43 44'), (9, b'OV DN DI NG ZR AC PE CY'),
                          (13, b'AX=1237  BX=0003'), (15, b'AX=1238  BX=0002'), (16, b'IP=0106'),
                          (17, b'hello\r\nProgram terminated normally'), (22, b'DS:0000=20CD'),
                          (26, b'NV UP EI PL ZR AC PE CY'), (31, b'CC 0B 30 40'), (36, b'CX=0201'),
                          (40, b'Access denied\r\n')):
            if marker not in check[f'T{i}.OUT']:
                raise RuntimeError(f'{variant} missing {marker!r} in session {i}')
        return check


def layout(variant, width, size, sectors):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'test.img'
        subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(width),
                        '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
        put(disk, 'AUTOEXEC.BAT', b'@ECHO Startup\r\n')
        put(disk, 'SAVE.IN', lines(['f100 l800 1a ff 00 42', 'n saved.bin', 'rcx', '800', 'w', 'q']))
        put(disk, 'LOAD.IN', lines(['rcx', '', 'd 8fc l4', 'q']))
        volume = images.boot(folder, disk, [(b'debug<save.in>save.out', b'')], variant)
        start = struct.unpack_from('<H', volume, 14)[0] * 512
        stride = struct.unpack_from('<H', volume, 22)[0] * 512
        if volume[start:start+stride] != volume[start+stride:start+2*stride]:
            raise RuntimeError(f'{variant} mismatched FAT mirrors')
        disk.write_bytes(volume)
        subprocess.run(['fsck.fat', '-n', disk], check=True)
        if subprocess.check_output(['mtype', '-i', disk, '::SAVED.BIN']) != b'\x1a\xff\x00B' * 512:
            raise RuntimeError(f'{variant} bad binary contents')
        loaded = images.boot(folder, disk, [(b'debug saved.bin<load.in>load.out', b'')], variant)
        disk.write_bytes(loaded)
        log = subprocess.check_output(['mtype', '-i', disk, '::LOAD.OUT'])
        if b'CX 0800\r\n' not in log or b'1A FF 00 42' not in log:
            raise RuntimeError(f'{variant} wrong load after reboot {log!r}')


if __name__ == '__main__':
    variants = reference.PORTS
    if reference.REFERENCE.is_file():
        variants = ('reference', *variants)
    else:
        print('original DEBUG.COM comparison skipped because the reference floppy is absent')
    with ThreadPoolExecutor(max_workers=len(variants)) as pool:
        expected, *others = pool.map(session, variants)
    for variant, actual in zip(variants[1:], others, strict=True):
        failures = list(reference.differences(variant, expected, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
    print(f'{len(SESSIONS)} DEBUG scripts and keyboard input passed on {", ".join(variants)}')
    for port in reference.PORTS:
        for geometry in ((12, 1440, 1), (12, 2880, 2), (16, 4096, 1)):
            layout(port, *geometry)
        print(f'{port} DEBUG binary save and reload passed on three FAT layouts')
