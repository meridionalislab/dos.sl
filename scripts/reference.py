#!/usr/bin/env python3
"""build a local dos 4 comparison system with the archived tools."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path('/code/Git/ms-dos/v4.0/src')
OUT = ROOT / 'bin/reference'


def release_files(source):
    """keep the original delivery order, including data files and drivers."""
    for line in (source / 'CPY.BAT').read_text().splitlines():
        if line.lower().startswith('copy '):
            yield line.split()[1][2:].replace('\\', '/').upper()


def inventory(source):
    """list partial implementations separately from the original rebuild."""
    names = list(release_files(source))
    # each entry identifies source modules for part of the interface.
    # omit programs that run only as original dos binaries on the guest cpu.
    modules = {
        'IO.SYS': (('kernel/cpu/bios', 'kernel/cpu/cpu-extended'), ('bios', 'extended')),
        'MSDOS.SYS': (('kernel/services', 'kernel/compat', 'kernel/prefix', 'kernel/process',
                       'kernel/resident', 'kernel/exec'),
                      ('dos', 'compat', 'prefix', 'process', 'resident', 'exec', 'loader')),
        'COMMAND.COM': ('programs/command/command', 'command'),
        'MODE.COM': ('programs/mode/mode', 'mode'),
        'IFSFUNC.EXE': ('programs/ifsfunc/ifsfunc', 'ifs'),
        'FILESYS.EXE': ('programs/filesys/filesys', 'ifs'),
        'DISKCOMP.COM': ('programs/diskcomp/diskcomp', 'diskcopy'),
        'SELECT.COM': ('programs/select/select', 'select'),
        'SELECT.EXE': ('programs/select/select', 'select'),
        'SELECT.DAT': ('programs/select/select', 'select'),
        'SELECT.HLP': ('programs/select/select', 'select'),
        'FDISK.EXE': ('programs/fdisk/fdisk', 'fdisk'),
        'DISKCOPY.COM': ('programs/diskcopy/diskcopy', 'diskcopy'),
        'BACKUP.COM': ('programs/backup/backup', 'backup'),
        'RESTORE.COM': ('programs/restore/restore', 'backup'),
        'DRIVER.SYS': ('drivers/block/driver', 'driver'),
        'RAMDRIVE.SYS': ('drivers/ramdrive/ramdrive', 'ramdrive'),
        'EMM386.SYS': ('drivers/emm386/emm386', 'emm386'),
        'XMAEM.SYS': ('drivers/xma/xma', 'xma'),
        'XMA2EMS.SYS': ('drivers/xma/xma', 'xma'),
        'SMARTDRV.SYS': ('drivers/smartdrv/smartdrv', 'smartdrv'),
        'COUNTRY.SYS': ('kernel/nls/country', 'country'),
        'KEYBOARD.SYS': ('drivers/keyboard/keyb-resident', 'keyb-input'),
        'ANSI.SYS': ('drivers/ansi/ansi', None),
        'FIND.EXE': ('programs/find/find', 'find'),
        'SORT.EXE': ('programs/sort/sort', 'sort'),
    }
    for name in ('APPEND.EXE', 'ASSIGN.COM', 'ATTRIB.EXE', 'CHKDSK.COM', 'COMP.COM', 'DEBUG.COM', 'EDLIN.COM', 'EXE2BIN.EXE', 'FASTOPEN.EXE', 'FC.EXE', 'FORMAT.COM',
                 'GRAFTABL.COM', 'JOIN.EXE', 'KEYB.COM', 'LABEL.COM', 'MEM.EXE', 'MORE.COM', 'NLSFUNC.EXE', 'RECOVER.COM', 'REPLACE.EXE', 'SHARE.EXE', 'SUBST.EXE', 'SYS.COM', 'TREE.COM', 'XCOPY.EXE'):
        module = Path(name).stem.lower()
        modules[name] = f'programs/{module}/{module}', module
    missing = modules.keys() - {Path(path).name for path in names}
    if missing:
        raise SystemExit('missing from CPY.BAT ' + ', '.join(sorted(missing)))
    manifest = OUT / 'manifest.json'
    artifacts = json.loads(manifest.read_text())['artifacts'] if manifest.exists() else {}
    if artifacts and artifacts.keys() != set(names):
        raise SystemExit('reference manifest disagrees with CPY.BAT')
    ports = ('src', 'asm')
    counts = [0, 0]
    verified = 0
    print(f'{"release file":43} {"original":10} {"src":39} asm')
    for relative in names:
        name = Path(relative).name
        original = 'missing' if artifacts else 'unknown'
        if digest := artifacts.get(relative):
            binary = OUT / name
            if not binary.is_file() or hashlib.sha256(binary.read_bytes()).hexdigest() != digest:
                raise SystemExit(f'reference copy differs from manifest for {name}')
            original = 'verified'
            verified += 1
        row = []
        for i, entry in enumerate(modules.get(name, (None, None))):
            if not entry:
                row.append('open')
                continue
            paths = []
            for module in (entry,) if isinstance(entry, str) else entry:
                path = ROOT / ports[i] / (module + '.sl')
                if not path.is_file():
                    raise SystemExit(f'missing port source {path}')
                paths.append(str(path.relative_to(ROOT / ports[i])))
            row.append(', '.join(paths))
            counts[i] += 1
        print(f'{relative:43} {original:10} {row[0]:39} {row[1]}')
    print(f'{len(names)} release files, {verified} verified against the local build manifest')
    for port, count in zip(ports, counts):
        print(f'{port} has {count} partial implementations and {len(names) - count} open')


def copy_source(source, dest):
    # masm counts bytes in comments and buildidx counts line endings
    binary = {'.SYS', '.CPI', '.OB', '.OBJ', '.LIB', '.EXE', '.COM'}
    lossy = []
    for item in source.rglob('*'):
        if not item.is_file():
            continue
        name = item.relative_to(source)
        target = dest / name
        target.parent.mkdir(exist_ok=True, parents=True)
        data = item.read_bytes()
        if item.suffix.upper() not in binary and b'\0' not in data:
            try:
                text = data.decode('utf-8')
            except UnicodeDecodeError:
                pass
            else:
                data = text.encode('cp437', errors='replace')
                if data.decode('cp437') != text:
                    lossy.append(str(name))
            data = data.replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')
        target.write_bytes(data)
    return lossy


def directories(src):
    yield from ('messages', 'mapper', 'boot', 'bios', 'dos')
    # build the remaining components even when a sibling needs absent c headers
    for category in ('CMD', 'DEV', 'MEMM'):
        text = (src / category / 'MAKEFILE').read_text()
        for folder in re.findall(r'(?im)^\s*cd\s+(?:\.\.\\)?(\w+)', text):
            yield category + '\\' + folder
    yield 'select'


def build(source, dosbox):
    with tempfile.TemporaryDirectory() as work:
        volume = Path(work) / 'disk'
        src = volume / 'src'
        lossy = copy_source(source, src)
        steps = ['d:', r'cd \src', 'call setenv',
                 r'set INCLUDE=d:\src\tools\bld\inc;%INCLUDE%', r'set LIB=d:\src\tools\bld\lib;%LIB%']
        for i, folder in enumerate(directories(src)):
            steps += ['cd \\src\\' + folder, f'nmake -x d:\\e{i}.log >d:\\b{i}.log']
        steps.append('echo complete>d:\\done')
        (volume / 'BUILD.BAT').write_bytes(('\r\n'.join(steps) + '\r\n').encode())
        env = dict(os.environ, XDG_CONFIG_HOME=work, XDG_DATA_HOME=work,
                   SDL_VIDEODRIVER='offscreen', SDL_AUDIODRIVER='dummy')
        with (OUT / 'build.log').open('wb') as log:
            subprocess.run([dosbox, '-noprimaryconf', '-nolocalconf', '-set', 'output = texture',
                            '-set', 'texture_renderer = software', '-set', 'cpu_cycles = 60000',
                            '-set', 'core = normal', '-c', f'mount d "{volume}"', '-c', 'd:',
                            '-c', 'call build.bat', '-c', 'exit'], env=env, cwd=work,
                           stdout=log, stderr=subprocess.STDOUT, check=True, timeout=600)
        if not (volume / 'DONE').is_file():
            raise SystemExit('reference build interrupted')
        with (OUT / 'nmake.log').open('wb') as log:
            for i, folder in enumerate(directories(src)):
                log.write((folder + '\n').encode())
                for kind in ('B', 'E'):
                    path = volume / f'{kind}{i}.LOG'
                    if path.exists():
                        log.write(path.read_bytes())
        artifacts = {}
        for relative in release_files(src):
            result = src / relative
            artifacts[relative] = None
            if result.is_file():
                artifacts[relative] = hashlib.sha256(result.read_bytes()).hexdigest()
                shutil.copyfile(result, OUT / result.name)
        report = dict(sources_with_replacement=lossy, artifacts=artifacts)
        (OUT / 'manifest.json').write_text(json.dumps(report, indent=2) + '\n')
        boot = (src / 'BOOT/MSBOOT.BIN').read_bytes()[0x7c00:0x7e00]
        if len(boot) != 512 or boot[-2:] != b'\x55\xaa':
            raise SystemExit('no original boot sector')
        if not all(artifacts[k] for k in ('BIOS/IO.SYS', 'DOS/MSDOS.SYS', 'CMD/COMMAND/COMMAND.COM')):
            raise SystemExit('reference kernel or shell unavailable')
        (OUT / 'boot.bin').write_bytes(boot)
        return report


def floppy(report):
    with tempfile.TemporaryDirectory() as folder:
        disk = Path(folder) / 'boot.img'
        subprocess.run(['mkfs.fat', '-i', '40001988', '-C', disk, '1440'], check=True)
        with disk.open('r+b') as out:
            sector = bytearray((OUT / 'boot.bin').read_bytes())
            sector[11:62] = out.read(62)[11:]
            out.seek(0)
            out.write(sector)
        programs = ['IO.SYS', 'MSDOS.SYS', 'COMMAND.COM']
        for name, digest in report['artifacts'].items():
            if name.startswith('CMD/') and digest and Path(name).name != 'COMMAND.COM':
                programs.append(Path(name).name)
        for name in programs:
            subprocess.run(['mcopy', '-i', disk, OUT / name, '::'], check=True)
        subprocess.run(['mcopy', '-i', disk, '-', '::AUTOEXEC.BAT'],
                       input=b'@echo off\r\nver\r\nvol\r\n', check=True)
        shutil.copyfile(disk, OUT / 'reference.img')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', default='dosbox')
    parser.add_argument('--source', type=Path, default=SOURCE)
    parser.add_argument('--inventory', action='store_true',
                        help='compare release files, local builds and partial ports without rebuilding')
    args = parser.parse_args()
    if args.inventory:
        inventory(args.source)
        raise SystemExit(0)
    OUT.mkdir(exist_ok=True, parents=True)
    results = build(args.source, args.dosbox)
    floppy(results)
    files = results['artifacts']
    print(f'{sum(map(bool, files.values()))} of {len(files)} release files available')
    for path, digest in files.items():
        if not digest:
            print(f'missing  {path}')
