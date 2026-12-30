"""ifsfunc, filesys and the local 5fh services on a dos disk without ifs drivers."""

from pathlib import Path
import shutil
import struct
import tempfile

import reference
from dos_services import client
from system import put, screen

EMPTY = b'No entries found\r\n'
BAD = 'Parameter format not correct'
EXTRA = 'Too many parameters'
SWITCH = 'Invalid switch'
KEYWORD = 'Invalid keyword'
RANGE = 'Parameter value not in allowed range'
ABSENT = 'Invalid function'
NETWORK = 'NET809: Network request not supported'
CONFIG = 'Invalid configuration'
RELOAD = 'IFSFUNC already installed'
ORIGINAL = all((reference.REFERENCE.parent / name).is_file()
               for name in ('reference.img', 'FILESYS.EXE', 'IFSFUNC.EXE'))


def fs_error(tail, message):
    return 'filesys ' + tail, 1, (message + '\r\n').encode(), ''


def install_error(tail, message):
    return 'ifsfunc ' + tail, 255, b'', message


PARSER = [
    install_error('?', EXTRA), install_error('/?', SWITCH), install_error('-x', EXTRA),
    install_error('d:', EXTRA), install_error('names', EXTRA), install_error('bad=5', KEYWORD),
    install_error('names=foo', BAD), install_error('names=-1', BAD),
    install_error('names=256', RANGE), install_error('names=65536', RANGE),
    install_error('names=4 names=5', EXTRA), install_error('names=2 /?', EXTRA),
    install_error('names=1 2', EXTRA), install_error('names=(2,4)', BAD),
    install_error('names=', BAD), install_error('names=+3', BAD),
]
FILES = [
    ('filesys', 202, EMPTY, ''), ('filesys a:', 202, EMPTY, ''),
    ('filesys z:', 202, EMPTY, ''), ('filesys abc', 202, EMPTY, ''),
    fs_error('/?', SWITCH), fs_error('/d', BAD), fs_error('a: /d /d', BAD),
    fs_error('x /d:4', BAD), fs_error('foo bar /d', BAD), fs_error('x /d=4', SWITCH),
    fs_error('a: b c d e', EXTRA), fs_error('a=b', KEYWORD), fs_error('e: abc xyz=3', KEYWORD),
    ('filesys z: random', 132, b'', ABSENT), ('filesys z: /d', 44, b'', ABSENT),
    ('filesys x /D', 44, b'', ABSENT), ('filesys a: b c d', 132, b'', ABSENT),
    ('filesys z: /d more', 132, b'', ABSENT),
]
ACTIVE = [
    ('filesys', 202, EMPTY, ''), ('filesys z: /d', 44, b'', NETWORK),
    ('filesys z: remote one', 132, b'', NETWORK), install_error('/?', RELOAD),
    install_error('names=2', RELOAD),
]


def reports(loaded):
    # the caller pushes ax=5600h for idispatch. an unhooked 2fh preserves ax.
    records = [(0xffff, 0xffff, 0, 0, 0),
               (0x56ff if loaded else 0x1100, 0 if loaded else 0xbeef, 0x1234, 0x5678, 0)]
    error, action, locus = (50, 0x0903, 0x333) if loaded else (1, 0x0704, 0x133)
    for op, bx in ((0, 2), (2, 0), (3, 2), (4, 0), (5, 0), (6, 0), (7, 0), (255, 0)):
        records.append((0x5f07 if op == 7 else error, bx, 0, 0, int(op != 7)))
        records.append((error, action, 0x133 if op == 7 else locus, 0, 0))
    records.extend([(15, 0, 0, 25, 1), (15, 0x0803, 0x233, 25, 0)] * 2)
    records.extend([
        (0x5f08, 0, 0, 0, 0), (15, 0x0803, 0x133, 0, 0),
        (0, 0, 0, 0, 0), (0xffff, 0, 0, 0, 0), (26, 0x0803, 0x133, 1, 0),
        (0x5f07, 0, 0, 0, 0), (26, 0x0803, 0x133, 0, 0),
        (0x4000, 0, 0, 0, 0),
    ])
    return b''.join(struct.pack('<5H', *record) for record in records)


def run(cases, guest=False):
    lines = ['@echo off', 'echo ifs tests']
    expected = [b'ifs tests']
    files = {}
    if guest:
        lines.append('ifscan>before')
        files['BEFORE'] = reports(False)
    for i, (command, code, payload, diagnostic) in enumerate(cases):
        lines.append(f'{command}>g{i}')
        if code < 255:
            lines.append(f'if errorlevel {code+1} echo high {i}>>fail')
        if code:
            lines.append(f'if not errorlevel {code} echo low {i}>>fail')
        files[f'G{i}'] = payload
        if diagnostic:
            expected.append(diagnostic.encode())
    if guest:
        lines.append('ifscan>after')
        files['AFTER'] = reports(True)
    lines.append('echo commands complete')
    with tempfile.TemporaryDirectory() as name:
        work = Path(name)
        for port in (('reference', *reference.PORTS) if ORIGINAL else reference.PORTS):
            disk = work / 'source.img'
            shutil.copyfile(reference.REFERENCE if port == 'reference' else reference.ROOT / 'bin/disk.img', disk)
            # load packed ifsfunc above the first 64 kib on original dos.
            put(disk, 'CONFIG.SYS', b'FILES=80\r\nBUFFERS=80\r\n')
            if guest:
                put(disk, 'IFSCAN.COM', client(work, 'ifs'))
            put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(lines) + '\r\n').encode())
            actual = reference.boot(work, disk, port)
            if actual.get('FAIL'):
                raise RuntimeError(f'{port} unexpected status {actual["FAIL"]!r}')
            if screen(work)[-len(expected)-2:-2] != expected:
                raise RuntimeError(f'{port} wrong diagnostic {screen(work)!r}')
            for key, data in files.items():
                found = actual.get(key, b'')
                if key not in actual or data != found:
                    pos = next((i for i, (x, y) in enumerate(zip(data, found)) if x != y),
                               min(len(data), len(found)))
                    raise RuntimeError(f'{port} {key} offset {pos} expected {data[pos:pos+10].hex()}, '
                                       f'got {found[pos:pos+10].hex()}')
            print(f'{port} passed {len(cases)} IFS commands' + (' and 60 guest reports' if guest else ''))


if __name__ == '__main__':
    if not ORIGINAL:
        print('original IFS guest comparisons skipped because the archive is absent')
    run(PARSER)
    run(FILES)
    for args in ('', ' names=0', ' NAMES=255', ' names =2'):
        run([('ifsfunc' + args, 0, b'', CONFIG), *ACTIVE], guest=True)
