"""keyb command, resident tables, multiplex calls and physical keyboard input."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import time

import reference
from console import monitor
from dos_services import client
from images import ROOT


KDF = ROOT / 'bin/reference/KEYBOARD.SYS'
VARIANTS = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
CON = 'Active code page not available from CON device\r\n'
ABSENT = 'KEYB has not been installed\r\n' + CON
MISSING = 'Bad or missing Keyboard Definition File\r\n'
MISMATCH = 'Keyboard ID specified is inconsistent with the selected keyboard layout\r\n'
NO_ROOM = 'Unable to create KEYB table in resident memory\r\n'
BASIC = [
    ('keyb', 0, ABSENT), ('keyb /?', 1, 'Invalid switch -  /?\r\n'),
    ('keyb /id:103', 1, 'Parameter value not allowed -  /id:103\r\n'),
    ('keyb ,850', 1, 'Invalid parameter -  ,\r\n'),
    ('keyb abc def', 1, 'Invalid parameter -  abc \r\n'),
    ('keyb gr,foo', 1, 'Invalid switch - foo\r\n'),
    ('keyb gr /ID=129', 1, 'Invalid switch - /ID=129\r\n'),
    ('keyb us', 2, MISSING), ('keyb 129', 2, MISSING), ('keyb', 0, ABSENT),
]

# the first code page in each release entry is its default.
LAYOUTS = {
    'US': (437, 850, 860, 863, 865), 'GR': (437, 850), 'SP': (850, 437),
    'PO': (850, 860), 'FR': (437, 850), 'DK': (850, 865), 'SG': (850, 437),
    'IT': (437, 850), 'UK': (437, 850), 'SF': (850, 437), 'BE': (850, 437),
    'NL': (437, 850), 'NO': (850, 865), 'CF': (863, 850), 'SV': (437, 850),
    'SU': (850, 437), 'LA': (850, 437),
}
ALTERNATES = {'FR': 120, 'IT': 142, 'UK': 168}
NORMAL = 'q a z y m shift-2 shift-3 shift-7 slash semicolon comma dot ret'
KEYS = [(code, NORMAL) for code in LAYOUTS]
KEYS += [(f'{code} /ID:{number}', NORMAL) for code, number in ALTERNATES.items()]
KEYS += [('GR,850', 'equal e equal spc equal x y ctrl-alt-f1 y ctrl-alt-f2 y alt_r-q ret'),
         ('FR', 'bracket_left e bracket_left spc bracket_left x ret')]


def report(code, page, number=None):
    kind = 'ID' if code.isdigit() else 'code'
    line = f'Current keyboard {kind}: {code}  code page: {page}\r\n'
    if number:
        line += f'Current keyboard ID: {number}\n\r'
    return line + CON


def put(disk, name, data):
    subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)


def run(variant, lines, files, feed=None):
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        disk = folder / 'input.img'
        source = reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img'
        shutil.copyfile(source, disk)
        put(disk, 'KEYBOARD.SYS', KDF.read_bytes())
        for name, payload in files.items():
            put(disk, name, client(folder, payload) if isinstance(payload, str) else payload)
        batch = ['@echo off', *lines, 'echo commands complete']
        put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(batch) + '\r\n').encode('ascii'))
        result = reference.boot(folder, disk, variant, feed=feed)
        if ('KEYB.COM' in result) != (variant == 'reference'):
            raise RuntimeError(f'{variant} unexpected KEYB.COM inventory')
        if result['KEYBOARD.SYS'] != KDF.read_bytes() or result.get('WRONG'):
            raise RuntimeError(f'{variant} definition file or error level mismatch {result.get("WRONG")}')
        return result


def normalized(data):
    # saved isr addresses and the resident segment depend on the machine.
    # require consistent segments and the release offset. check all other
    # bytes, including linked state tables and all the saved carry flags.
    rows = [list(row) for row in struct.iter_unpack('<7H', data[:126])]
    if len(data) == 126:
        assert rows[0] == [0xad80, 0x6666, 0x1234, 0x2345, 0x123, 0x456, 1]
        return data
    assert rows[0][4] and rows[0][4] == rows[-1][4]
    for row in (rows[0], rows[-1]):
        assert row[0] == 65535 and row[-2:] == [0x10dc, 0]
        row[4] = 0
    assert rows[3][-2:] == [65535, 1] and [r[-1] for r in rows[4:7]] == [1, 0, 0]
    assert data[138:142] == b'\x00\x10\x00\xc0' and data[-2:] == b'\0\0'
    return b''.join(struct.pack('<7H', *row) for row in rows) + data[138:]


def diagnostics(variant):
    larger = bytearray(KDF.read_bytes())
    larger[16] += 1
    cases = [
        ('keyb', 0, ABSENT), ('keyb gr', 0, ''), ('keyb', 0, report('GR', 437)),
        ('keyb gr,,max.sys', 3, NO_ROOM), ('keyb', 0, report('GR', 437)),
        ('keyb xx', 1, 'Invalid keyboard code specified\r\n'),
        ('keyb 999', 1, 'Invalid keyboard ID specified\r\n'),
        ('keyb us /ID:103', 1, MISMATCH), ('keyb be /ID:120', 1, MISMATCH),
        ('keyb gr,860', 1, 'Invalid code page specified\r\n'),
        ('keyb gr,,bad.sys', 2, MISSING), ('keyb gr,437,missing.sys', 2, MISSING),
        ('keyb gr,850,keyboard.sys extra', 1, 'Too many parameters - extra\r\n'),
        ('keyb', 0, report('GR', 437)),
        ('keyb /ID:120 fr', 0, ''), ('keyb', 0, report('FR', 437, 120)),
        ('keyb uk,850,keyboard.sys /id:168', 0, ''), ('keyb', 0, report('UK', 850, 168)),
        ('keyb 103', 0, ''), ('keyb', 0, report('103', 437)),
        ('keyb 000', 0, ''), ('keyb', 0, report('0', 850)),
        ('keyb sg /id:0', 0, ''), ('keyb', 0, report('SG', 850)),
        ('keyb gr 850 keyboard.sys', 0, ''), ('keyb', 0, report('GR', 850)),
    ]
    lines = ['kbinfo>before']
    for i, (command, code, _) in enumerate(cases):
        lines += [f'{command}>r{i}', f'if errorlevel {code+1} echo high{i}>>wrong']
        if code:
            lines.append(f'if not errorlevel {code} echo low{i}>>wrong')
    lines += ['kbinfo>after']
    data = run(variant, lines, {'KBINFO.COM': 'keyb', 'MAX.SYS': bytes(larger), 'BAD.SYS': b'broken'})
    for i, (command, _, message) in enumerate(cases):
        if data.get(f'R{i}') != message.encode('ascii'):
            raise RuntimeError(f'{variant} {command} returned {data.get(f"R{i}")!r}')
    return {name: normalized(data[name]) for name in ('BEFORE', 'AFTER')}


def tables(variant):
    entries = [(name, page, None) for name, pages in LAYOUTS.items() for page in pages]
    entries += [(name, page, number) for name, number in ALTERNATES.items() for page in LAYOUTS[name]]
    lines = []
    for i, (name, page, number) in enumerate(entries):
        switch = f' /id:{number}' if number else ''
        lines += [f'keyb {name},{page}{switch}', f'if errorlevel 1 echo fail{i}>>wrong',
                  f'keyb>r{i}', f'kbinfo>v{i}']
    data = run(variant, lines, {'KBINFO.COM': 'keyb'})
    reports = {}
    for i, (name, page, number) in enumerate(entries):
        label = f'{name},{page}/{number}'
        if data[f'R{i}'] != report(name, page, number).encode('ascii'):
            raise RuntimeError(f'{variant} failed to install {label}')
        reports[label] = normalized(data[f'V{i}'])
    return reports


def keyboard(variant):
    lines = []
    for i, (name, _) in enumerate(KEYS):
        lines += [f'keyb {name}', f'if errorlevel 1 echo fail{i}>>wrong',
                  f'echo input {i}', f'keyin>k{i}']
    sent = 0

    def send(channel, rows):
        nonlocal sent
        if sent == len(KEYS) or f'input {sent}'.encode() not in rows:
            return
        time.sleep(0.15)
        for chord in KEYS[sent][1].split():
            keys = [dict(type='qcode', data=k) for k in chord.split('-')]
            monitor(channel, 'send-key', keys=keys, **{'hold-time': 24})
            time.sleep(0.08)
        sent += 1

    data = run(variant, lines, {'KEYIN.COM': 'keybin'}, send)
    words = {f'{i}-{name}': data[f'K{i}'] for i, (name, _) in enumerate(KEYS)}
    if (words['0-US'][::2] != b'qazym@#&/;,.\r' or words['4-FR'][::2] != b'aqwy,237!m;:\r'
            or words['20-GR,850'][::2] != b'\x82\xef\xefxzyz@\r'
            or words['21-FR'][::2] != b'\x88^^x\r'):
        raise RuntimeError(f'{variant} incorrect physical keyboard translation {words!r}')
    return words


def damaged(variant):
    # exercise defensive bounds with invalid kdfs only on the two ports.
    # a rejected reload must preserve every byte of the resident table.
    from mem import row

    original = KDF.read_bytes()
    assert original[28:30] == b'GR'
    entry = int.from_bytes(original[30:34], 'little')
    logic = int.from_bytes(original[entry+4:entry+8], 'little')
    common = logic + int.from_bytes(original[logic:logic+2], 'little')
    changes = [(24, 2), (30, 4), (entry+4, 4), (entry+12, 4),
               (logic, 2), (common, 2), (common+4, 2)]
    files = {'KBINFO.COM': 'keyb'}
    lines = ['keyb gr,850', 'kbinfo>before']
    for i, (start, width) in enumerate(changes):
        name = f'BAD{i}.SYS'
        files[name] = original[:start] + b'\xff' * width + original[start+width:]
        lines += [f'keyb gr,437,{name}>r{i}', f'if errorlevel 3 echo high{i}>>wrong',
                  f'if not errorlevel 2 echo low{i}>>wrong']
    lines += ['kbinfo>after', 'mem /program>map']
    data = run(variant, lines, files)
    if (data['BEFORE'] != data['AFTER'] or len(data['BEFORE']) <= 126
            or row(0x44dc, 'KEYB', len(data['BEFORE']) - 126, 'Data') not in data['MAP']
            or any(data[f'R{i}'] != MISSING.encode('ascii') for i in range(len(changes)))):
        raise RuntimeError(f'{variant} damaged KDF error or resident state mismatch')
    print(f'{variant} retained KEYB state after {len(changes)} damaged definition files')


def compare(test):
    with ThreadPoolExecutor(max_workers=len(VARIANTS)) as pool:
        expected, *others = pool.map(test, VARIANTS)
    for variant, actual in zip(VARIANTS[1:], others, strict=True):
        failures = list(reference.differences(variant, expected, actual))
        if failures:
            raise RuntimeError('\n'.join(failures))
    print(f'KEYB {test.__name__} passed on {", ".join(VARIANTS)} ({len(expected)} records)')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        reference.utility_cases(Path(work), 'KEYB',
                                [(cmd, level, msg.encode('ascii'), None) for cmd, level, msg in BASIC])
    if not reference.REFERENCE.is_file():
        print('original KEYB comparison skipped because the reference floppy is absent')
    if KDF.is_file():
        for test in (diagnostics, tables, keyboard):
            compare(test)
        for variant in reference.PORTS:
            damaged(variant)
    else:
        print('KEYB installation and input skipped because the local KEYBOARD.SYS is absent')
