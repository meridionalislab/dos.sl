"""compare config.sys country selection and live tables across page changes."""
import argparse
from pathlib import Path
import struct
import tempfile

import nlsfunc
import reference
from dos_services import client
from system import screen

TABLE = reference.REFERENCE.with_name('COUNTRY.SYS')
STEPS = ['echo country ready', 'legacy >initial', 'show >first', 'chcp >page', 'nlsfunc',
         'chcp 850', 'legacy >second', 'show >upper', 'chcp 437', 'legacy >third', 'show >last']
SAMPLES = ('001,850', '033,437', '044', '045', '046,850', '358', '002,863', '081', '082,934',
           '086,936', '088,938', '081,437', '972,862', '785,864', '351,860')


def cases(data, all_pages):
    start, = struct.unpack_from('<I', data, 19)
    size, = struct.unpack_from('<H', data, start)
    records = {struct.unpack_from('<HH', data, p + 2): data[p:p + 14]
               for p in range(start + 2, start + 2 + size * 14, 14)}
    pairs = dict.fromkeys(SAMPLES)
    if all_pages:
        pairs.update(dict.fromkeys(f'{country:03},{page}' for country, page in records))
    for spec in pairs:
        yield spec, 'country.sys', data
    # at the second nlsfunc control-buffer refill a row is read
    # twice. move country 88's fallback inside and outside that limit.
    for count, index in ((35, 34), (36, 35), (36, 34)):
        rows = [records[88, 938]] * count
        rows[index] = records[88, 437]
        custom = data[:start] + struct.pack('<H', count) + b''.join(rows) + data[start + 2 + count * 14:]
        yield '088,938,CUSTOM.SYS', 'custom.sys', custom
    yield '033, 850,CUSTOM.SYS', 'custom.sys', data
    yield '044,,CUSTOM.SYS', 'custom.sys', data
    yield '044,,MISS.SYS', 'country.sys', data
    yield '049', '', b''
    yield '033,850,ERR.SYS', 'err.sys', b'broken'
    for spec in ('033,CUSTOM.SYS', '999', '001,852', '033,0', '0x21', ''):
        yield spec, 'country.sys', data


def run(variant, spec, name, data):
    with tempfile.TemporaryDirectory() as td:
        folder = Path(td)
        files = {'CONFIG.SYS': f'lastdrive=z\r\ncountry={spec}\r\n'.encode(),
                 'LEGACY.COM': client(folder, 'country_info')}
        if name:
            files[name] = data
        tree = nlsfunc.boot(folder, variant, STEPS, files)
        rows = screen(next(directory for directory in folder.iterdir() if directory.is_dir()))
        report = {key: tree[key] for key in ('INITIAL', 'FIRST', 'PAGE', 'SECOND', 'UPPER', 'THIRD', 'LAST')}
        for key in ('INITIAL', 'SECOND', 'THIRD'):
            assert len(report[key]) == 132, (variant, key, len(report[key]))
        for key in ('FIRST', 'UPPER', 'LAST'):
            assert len(report[key]) == 522, (variant, key, len(report[key]))
        assert b'country ready' in rows
        report['CONSOLE'] = b'\n'.join(rows[2:-2])
        return report


def malformed(variant, data):
    # a bad final record must leave every earlier table in the active set.
    root, = struct.unpack_from('<I', data, 19)
    count, = struct.unpack_from('<H', data, root)
    directory = next(struct.unpack_from('<I', data, p + 10)[0]
                     for p in range(root + 2, root + 2 + count * 14, 14)
                     if struct.unpack_from('<HH', data, p + 2) == (1, 850))
    count, = struct.unpack_from('<H', data, directory)
    lead = dict(struct.unpack_from('<HI', data, p + 2)
                for p in range(directory + 2, directory + 2 + count * 8, 8))[7]
    steps = ['show >first', 'legacy >one', 'nlsfunc bad.sys', 'chcp 850', 'legacy >two', 'show >last']
    with tempfile.TemporaryDirectory() as td:
        folder = Path(td)
        files = {'CONFIG.SYS': b'country=001,437\r\n', 'COUNTRY.SYS': data,
                 'LEGACY.COM': client(folder, 'country_info')}
        for bad in (b'\x08\0' + bytes(8), b'\x06\0\x81\x9f\xe0\xfc\xff\xff', b'\x04\0\x81\xbf\0'):
            files['BAD.SYS'] = data[:lead + 8] + bad
            tree = nlsfunc.boot(folder, variant, steps, files)
            assert len(tree['ONE']) == 132 and tree['ONE'] == tree['TWO'], (variant, bad)
            assert len(tree['FIRST']) == 522 and tree['FIRST'][1:3] == struct.pack('<H', 437)
            assert tree['FIRST'][1:] == tree['LAST'][1:], (variant, bad)
        print(f'{variant} kept the previous page after three malformed lead-byte records', flush=True)


def queries(variant, data):
    with tempfile.TemporaryDirectory() as td:
        folder = Path(td)
        files = {'NLSREAD.COM': client(folder, 'country_calls'), 'COUNTRY.SYS': data}
        commands = ['nlsread >before', 'nlsfunc', 'nlsread >after', 'del country.sys', 'nlsread >gone']
        tree = nlsfunc.boot(folder, variant, commands, files)
        results = {}
        for stage in ('BEFORE', 'AFTER', 'GONE'):
            blob = tree[stage]
            assert len(blob) == 56 * 308, (variant, stage, len(blob))
            for i in range(56):
                results[f'{stage}-{i}'] = blob[i * 308:(i + 1) * 308]
        return results


def exercise(all_pages):
    if not (TABLE.is_file() and reference.REFERENCE.is_file()):
        print('COUNTRY.SYS startup comparisons skipped, original release absent')
        return
    data = TABLE.read_bytes()
    expected = queries('reference', data)
    for variant in reference.PORTS:
        if errors := list(reference.differences(variant, expected, queries(variant, data))):
            raise RuntimeError('country queries\n' + '\n'.join(errors))
        print(f'{variant} matched {len(expected)} country calls with extended errors', flush=True)
        malformed(variant, data)
    for case in cases(data, all_pages):
        expected = run('reference', *case)
        for variant in reference.PORTS:
            result = run(variant, *case)
            if errors := list(reference.differences(variant, expected, result)):
                raise RuntimeError(f'COUNTRY={case[0]}\n' + '\n'.join(errors))
        print(f'both ports matched COUNTRY={case[0]} including page changes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--all-pages', action='store_true', help='exercise every release directory entry')
    exercise(parser.parse_args().all_pages)
