"""check share modes, installation, aliases and int 21h range locks."""

from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from images import ROOT


def command(tail='', message=''):
    return ('share' + tail, 255 if message else 0, b'', message.encode())


DUPLICATE = 'SHARE already installed'
CASES = [
    command(' /?', 'Invalid switch -  /?'),
    command('/X', 'Invalid switch - /X'),
    command(' /F:0', 'Parameter value not in allowed range -  /F:0'),
    command(' /L:65536', 'Parameter value not in allowed range -  /L:65536'),
    command(' /F:abc', 'Parameter format not correct -  /F:abc'),
    command(' /l:', 'Parameter format not correct -  /l:'),
    command(' /l:9000', 'Insufficient memory'),
    command(' /f:65535', 'Insufficient memory'),
    command(' bad', 'Parameter format not correct -  bad'),
    command(' /n', 'Invalid switch -  /n'),
    command(' /l:1 /f:3/l:20'),
    command('', DUPLICATE),
    command(' /nc'), command(' /NC'), command(), command(' /l', DUPLICATE),
    command(' /f', DUPLICATE), command(' /f:1 /f:2', DUPLICATE),
    command(' /l:0', 'Parameter value not in allowed range -  /l:0'),
]


def status(*values):
    return b''.join(struct.pack('<HB', abs(x), 255 if x < 0 else 0) for x in values)


# the original dos guest opens the row mode first, then the column mode.
# pair encodes success (.), a sharing violation (32) or a failed critical error (83).
MATRIX = [
    '...SSSSSSSSSSSS', '...SSSSSSSSSSSS', '...SSSSSSSSSSSS',
    'FFFSSSSSSSSSSSS', 'FFFSSSSSSSSSSSS', 'FFFSSSSSSSSSSSS',
    'FFFSSS.SSSSS.SS', 'FFFSSSSSS.SS.SS', 'FFFSSSSSSSSS.SS',
    'FFFSSSS.SSSSS.S', 'FFFSSSSSSS.SS.S', 'FFFSSSSSSSSSS.S',
    'FFFSSS...SSS...', 'FFFSSSSSS......', 'FFFSSSSSSSSS...',
]
PAIR = {'.': b'\0\0', 'S': b'\x05\x20', 'F': b'\x05\x53'}
CHECKED = b''.join(PAIR[c] for row in MATRIX for c in row)
READY = b'\xff\x10' + status(-6, 0, -33, -33, -33, -33, 0, 0, 0, -33, 0, -1, 0,
                            -33, -33, -33, 0, 0, -5, 5)
TRANSFER = status(4, -5, -5, 1, 4, 1, 1, 1)


def exercise(folder, port, count):
    work = folder / f'{port}-{count}'
    work.mkdir()
    disk = work / 'input.img'
    shutil.copyfile(reference.REFERENCE if port == 'reference' else ROOT / 'bin/disk.img', disk)
    lines = [
        '@echo off', 'opens>free', 'ranges>absent', 'limits>none', 'transfer>unlocked',
        'share /l:1' if count == 20 else 'share /f:4096 /l:30',
        'opens>checked', 'ranges>ready', 'limits>slots', 'transfer>locked',
        'share /nc', 'opens>quiet', 'transfer>again', 'ranges>query', 'opens>resumed',
        'echo commands complete',
    ]
    files = {'AUTOEXEC.BAT': ('\r\n'.join(lines) + '\r\n').encode(), 'LOCK.TXT': bytes(256)}
    for dest, test in [('OPENS', 'open'), ('RANGES', 'lock'), ('LIMITS', 'limits'), ('TRANSFER', 'io')]:
        files[dest + '.COM'] = client(work, 'share_' + test)
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    actual = reference.boot(work, disk, port)
    expected = {
        'FREE': bytes(450), 'ABSENT': b'\x00\x10' + status(-6, *([-1] * 17), 6, 5),
        'NONE': struct.pack('<HHH', 1, 0, 1), 'UNLOCKED': status(4, 1, 1, 1) * 2,
        'CHECKED': CHECKED, 'READY': READY, 'SLOTS': struct.pack('<HHH', 33, count, 0),
        'LOCKED': TRANSFER, 'QUIET': bytes(450), 'AGAIN': TRANSFER,
        'QUERY': READY, 'RESUMED': CHECKED, 'LOCK.TXT': bytes(256),
    }
    found = {name: data for name, data in actual.items() if name in expected}
    failures = list(reference.differences(port, expected, found))
    if failures:
        raise RuntimeError('\n'.join(failures))
    print(f'{port} passed 225 mode pairs in four states, aliases, I/O and {count} range locks')


def file_list(folder, variant):
    work = folder / f'{variant}-list'
    work.mkdir()
    disk = work / 'input.img'
    shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
    lines = ['@echo off', 'query>absent']
    for case in 'ABC':
        lines += [f'bulk {case}', f'ren close{case}.bin no_{case}']
    lines += ['share', 'query>status']
    lines += [f'bulk {case}' for case in 'ABCDEFGHIJKL']
    lines += [f'parent {case}' for case in 'ABC']
    lines += ['share /nc', 'query<config.sys>quiet', 'echo commands complete', '']
    files = {'AUTOEXEC.BAT': '\r\n'.join(lines).encode(), 'CONFIG.SYS': b'FILES=32\r\n',
             'ONE.TXT': bytes(256), 'SUB/FILE.DAT': bytes(256), 'QUERY.COM': client(work, 'share_list'),
             'BULK.COM': client(work, 'share_close'), 'PARENT.COM': client(work, 'share_parent')}
    subprocess.run(['mmd', '-i', disk, '::SUB'], check=True)
    for name, data in files.items():
        subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
    actual = reference.boot(work, disk, variant)
    report = {name: actual.get(name, b'') for name in ('ABSENT', 'STATUS', 'QUIET')}
    assert all(len(data) == 7 * 12 * 48 for data in report.values()), variant
    assert report['ABSENT'] == struct.pack('<4H40x', 1, 0xaaaa, 0xbbbb, 0xffff) * 84
    # the independent second open precedes the descriptor with two locks.
    # closing one duplicate keeps both locks, closing the last releases them.
    locked = struct.pack('<4H40s', 64, 0, 2, 0, b'A:\\ONE.TXT')
    for snapshot in (1, 2):
        pos = (snapshot * 12 + 4) * 48
        assert report['STATUS'][pos:pos+48] == locked, (variant, snapshot)
    assert report['STATUS'].count(locked) == 2, variant
    # each close report saves the affected job slots and subsequent i/o.
    sizes = {f'NO_{c}': 52 for c in 'ABC'}
    sizes.update({f'CLOSE{c}.BIN': 52 for c in 'ABCDEFGHIJKL'})
    sizes.update({f'RUN{role}{c}.BIN': n for role, n in [('P', 24), ('C', 28)] for c in 'ABC'})
    for name, length in sizes.items():
        report[name] = actual.get(name, b'')
        assert len(report[name]) == length, (variant, name, report[name])
    assert report['CLOSEA.BIN'][8:12] == bytes([255, 255, 255, 5])
    assert report['RUNPA.BIN'][4:8] == bytes([255] * 4)
    assert report['RUNPB.BIN'][:4] == report['RUNPB.BIN'][4:8]
    assert report['RUNPC.BIN'][4:8] == bytes([255, 255, 4, 255])
    print(f'{variant} passed 252 queries, 15 bulk close cases and three parent/child runs')
    return report


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='share-') as name:
        folder = Path(name)
        reference.utility_cases(folder, 'SHARE', CASES)
        print(f'both ports passed {len(CASES)} SHARE commands')
        variants = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
        for variant in variants:
            for n in (20, 30):
                exercise(folder, variant, n)

        expected = file_list(folder, variants[0])
        for variant in variants[1:]:
            failures = list(reference.differences(variant, expected, file_list(folder, variant)))
            if failures:
                raise RuntimeError('\n'.join(failures))
