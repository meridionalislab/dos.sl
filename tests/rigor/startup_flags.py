"""compare bios/sysconf startup options and the flags shared with command."""
from pathlib import Path
import shutil
import tempfile

import reference
from dos_services import client
from images import ROOT
from system import put, screen

# group independent lines to check line numbers and retained values.
BOOTS = [
    ('', 5, False),
    ('break on\nlastdrive z', 26, True),
    ('LASTDRIVE= A:\nBREAK = OFF', 2, False),
    ('lastdrive=b\nbreak=1', 2, False),
    ('lastdrive=c\nbreak=on\nbreak=off', 3, False),
    ('lastdrive=z:\nbreak=on,', 26, True),
    ('lastdrive=more\nbreak=\ncpsw=bad', 5, False),
    ('lastdrive=z x\nbreak=on;off', 5, False),
    ('lastdrive=1\nlastdrive=\nlastdrive=cc', 5, False),
    ('lastdrive=z\nlastdrive=a\nbreak=off junk', 2, False),
    ('lastdrive=z\nlastdrive=ba\nbreak=on\nbreak=bad', 26, True),
    ('lastdrive=e;\ncpsw=on\nmultitrack=on', 5, False),
    ('lastdrive==z\ncpsw=off\nmultitrack=off', 26, False),
    ('lastdrive=+\nlastdrive=zz:\nmultitrack=bad', 5, False),
    ('lastdrive=aaa bbb\nlastdrive=\\\nbreak=no', 5, False),
    ('break=on\nbreak=off wrong\nlastdrive=F', 6, True),
]


def boot(variant, config, lines, *, seed_status=False):
    with tempfile.TemporaryDirectory() as name:
        work = Path(name)
        disk = work / 'guest.img'
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        batch = ['@echo off', *lines, 'echo commands complete', '']
        put(disk, 'AUTOEXEC.BAT', '\r\n'.join(batch).encode())
        put(disk, 'CONFIG.SYS', (config.replace('\n', '\r\n') + '\r\n').encode())
        if seed_status:
            put(disk, 'CODE.COM', bytes.fromhex('b8 07 4c cd 21'))
        else:
            put(disk, 'QUERY.COM', client(work, 'startup_flags'))
        tree = reference.boot(work, disk, variant)
        return tree, screen(work)[2:-2]


def settings(variant, cfg, drives, checking):
    tree, messages = boot(variant, cfg, ['break>b1', 'verify>v1', 'query>q', 'break>b2', 'verify>v2'])
    raw = tree.get('Q', b'')
    expected = b'BREAK is on\r\n' if checking else b'BREAK is off\r\n'
    assert tree.get('B1') == expected and tree.get('V1') == b'VERIFY is off\r\n', (variant, cfg, messages)
    assert len(raw) == 71 and (raw[0], raw[3]) == (drives, checking), (variant, cfg, raw)
    assert tree['B2'] == b'BREAK is on\r\n' and tree['V2'] == b'VERIFY is on\r\n', (variant, cfg)
    return raw, messages


SHOW = ('', '  ', '=', ' =', '= ')
ENABLE = (' on', ' on,', ' =on', '=on', '    on', '   =   on', '\toN', ' on\t', ' on , ')
DISABLE = (' off', '=OFF', ' = off,', ' OFF ,', '\tOff\t')
LITERAL = (' yes', ' garbage', ' ON bad', ' ON ON', ' on;', ' ON/x', '/x',
           ' ,on', ';on', ',on', '==on', ' ;', ' ,', '+on', ' .', '.', '/?',
           '   abc def', ' on=', ' on,,', ' .hello', ':hello', '"hello"', '\\hello',
           ' (hello)', '=foo', ' =foo', '   .  ', ' -h', ' [word]', ' on.', ' on:',
           '\t off;', ' on+', ' on, x', '    q=q')


def switches(variants, key, tails):
    lines = ['code.com']
    outputs = {}
    messages = []
    for i, tail in enumerate(tails):
        # a query or a bad argument must leave the previous state intact.
        before = 'on' if tail in DISABLE or (tail not in ENABLE and i % 2) else 'off'
        after = 'on' if tail in ENABLE else 'off' if tail in DISABLE else before
        lines.extend([f'@{key} {before}', f'@{key}{tail}>t{i}',
                      f'@if errorlevel 8 echo high {i}>>fail',
                      f'@if not errorlevel 7 echo low {i}>>fail', f'@{key}>r{i}'])
        state = f'{key} is {after}\r\n'.encode()
        outputs[f'R{i}'] = state
        outputs[f'T{i}'] = state if tail in SHOW else b''
        if tail in LITERAL:
            if key == 'ECHO':
                outputs[f'T{i}'] = (tail[1:] + '\r\n').encode()
            else:
                messages.append(b'Must specify ON or OFF')
    lines.append('@echo off')
    for variant in variants:
        tree, actual = boot(variant, '', lines, seed_status=True)
        assert not tree.get('FAIL'), (variant, key, tree['FAIL'])
        assert actual == messages, (variant, key, tails, actual, messages)
        for name, data in outputs.items():
            assert tree.get(name) == data, (variant, key, tails[int(name[1:])], name, tree.get(name), data)


def exercise():
    variants = ('reference', *reference.PORTS) if reference.REFERENCE.is_file() else reference.PORTS
    for case in BOOTS:
        expected = settings(variants[0], *case)
        for variant in variants[1:]:
            actual = settings(variant, *case)
            if actual != expected:
                raise RuntimeError(f'{case} expected {expected}, {variant} returned {actual}')
        print(f'{variants} agreed on {case[0]!r}, including all 14 register records', flush=True)
    tails = SHOW + ENABLE + DISABLE + LITERAL
    for key in ('BREAK', 'VERIFY', 'ECHO'):
        for start in range(0, len(tails), 16):
            switches(variants, key, tails[start:start + 16])
        print(f'{variants} passed {len(tails)} {key} cases with redirection and status checks', flush=True)
    if not reference.REFERENCE.is_file():
        print('original startup flag comparisons skipped because the release is absent')


if __name__ == '__main__':
    exercise()
