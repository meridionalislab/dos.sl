#!/usr/bin/env python3
"""make a new private select source and an empty destination from the local us build."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

REFERENCE = Path(__file__).resolve().parents[1] / 'bin/reference'
FILES = ('IO.SYS', 'MSDOS.SYS', 'COMMAND.COM', 'KEYB.COM', 'KEYBOARD.SYS', 'COUNTRY.SYS',
         'FORMAT.COM', 'SYS.COM', 'DISKCOPY.COM', 'DRIVER.SYS', 'MODE.COM', 'NLSFUNC.EXE',
         'RAMDRIVE.SYS', 'REPLACE.EXE', 'SHARE.EXE', 'SELECT.DAT', 'SELECT.HLP')


def prepare(folder):
    manifest = REFERENCE / 'manifest.json'
    if not manifest.is_file():
        raise SystemExit('Run scripts/reference.py to rebuild the original US DOS files first.')
    artifacts = json.loads(manifest.read_text())['artifacts']
    hashes = {Path(path).name: digest for path, digest in artifacts.items()}
    files = {}
    for name in FILES:
        source = REFERENCE / name
        if not source.is_file():
            raise SystemExit(f'Missing local DOS file {source}')
        data = source.read_bytes()
        if hashlib.sha256(data).hexdigest() != hashes.get(name):
            raise SystemExit(f'{source} does not match the local DOS manifest')
        files[name] = data
    try:
        folder.mkdir(mode=0o700)
    except FileExistsError:
        raise SystemExit(f'Choose a new directory. {folder} already exists.') from None
    install = folder / 'install.img'
    target = folder / 'startup.img'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-F', '12', install, '1440'], check=True)
    files['AUTOEXEC.BAT'] = b'@echo off\r\nselect menu\r\n'
    for name, data in files.items():
        subprocess.run(['mcopy', '-i', install, '-', '::' + name], input=data, check=True)
    with target.open('xb') as disk:
        disk.truncate(1440 * 1024)
    print(f'Created {install} and {target}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path, help='new directory for two disposable images')
    prepare(parser.parse_args().folder.resolve())
