"""check mem against the guest psp, arena header and bios data area."""

from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile

import reference
from dos_services import client
from images import ROOT
from system import put

# int 15h/ah=88h reports at most 63 mib on the 96 mib port machine.
EXTENDED = (f'\r\n{0xfc00 * 1024:10} bytes total extended memory\r\n'
            f'{0xfc00 * 1024:10} bytes available extended memory\r\n').encode()
EXE = ROOT / 'bin/reference/MEM.EXE'
HEADER = (b'\r\n  Address     Name          Size       Type \r\n  '
          + b'     '.join(b'\xc4' * n for n in (7, 8, 6, 6)) + b'\r\n')
ERRORS = (
    ('mem /?', b'Invalid switch -  /?'),
    ('MEM/D', b'Invalid switch - /D'),
    ('mem /P', b'Invalid switch -  /P'),
    ('mem /program = value', b'Invalid switch -  /program=value'),
    ('mem /debu', b'Invalid switch -  /debu'),
    ('mem foo', b'Too many parameters -  foo'),
    ('mem ,', b'Too many parameters -  ,'),
    ('mem x = y', b'Invalid keyword -  x=y'),
    ('mem /debug:', b'Parameter format not correct -  /debug:'),
    ('mem /program:xx', b'Parameter format not correct -  /program:xx'),
    ('mem /debug =,,foo', b'Invalid switch -  /debug=,,'),
    ('mem /program:x=,abc', b'Parameter format not correct -  /program:x=,'),
    ('mem /debug=xx', b'Invalid switch -  /debug=xx'),
    ('mem   /PrOGraM   /debug', b'Too many parameters - /debug'),
    ('mem/debug/Program', b'Too many parameters - /Program'),
    ('mem /program /program', b'Too many parameters - /program'),
    ('mem /debug /?', b'Invalid switch - /?'),
    ('mem /debug /debug:X', b'Parameter format not correct - /debug:X'),
    ('mem /debug ,foo', b'Too many parameters - ,'),
    ('mem /debug x,y', b'Too many parameters - x,'),
    ('mem /bad\x81@x', b'Invalid switch -  /bad\x81@'),
    ('mem /' + 'x' * 50, b'Invalid switch -  /' + b'x' * 38),
)


def row(address, owner, size, kind):
    return f'  {address:06X}      {owner:8}     {size:06X}     {kind:10}\r\n'.encode()


def driver(name):
    return f'                  {name:8}              System Device Driver \r\n'.encode()


def check_report(variant, layout, summary, program, debug, residents):
    psp, top, parent, env, kib, system, first, owner, count = struct.unpack('<9H', layout)
    if owner != psp or psp + count != top or top != kib * 64:
        raise RuntimeError(f'{variant} inconsistent COM allocation {layout.hex()}')
    # dos adds the bios carve-out back to the physical total.
    base = (f'\r\n\r\n{640 * 1024:10} bytes total memory\r\n'
            f'{kib * 1024:10} bytes available\r\n'
            f'{count * 16:10} largest executable program size\r\n').encode()
    common = (HEADER + row(0, '', 1024, 'Interrupt Vector')
              + row(0x400, '', 256, 'ROM Communication Area')
              + row(0x500, '', 512, 'DOS Communication Area') + b'\r\n'
              + row(0x700, 'IO', system * 16 - 0x700, 'System Program'))
    devices = b''.join(driver(name) for name in ('CON', 'AUX', 'PRN', 'CLOCK$'))
    if variant == 'reference':
        # the reference shell, mem.exe and resident programs occupy their
        # own mcbs. check these rows at their guest addresses.
        if not (summary.startswith(base) and re.fullmatch(
                rb'\r\n( *[0-9]+) bytes total extended memory\r\n\1 bytes available extended memory\r\n',
                summary[len(base):])):
            raise RuntimeError(f'unexpected DOS memory summary {summary!r}')
        if not (program.startswith(common + b'\r\n' + row(
                system * 16, 'MSDOS', (first - system) * 16, 'System Program'))
                and debug.startswith(common + devices)
                and program.endswith(summary) and debug.endswith(summary)
                and b'System Device Driver' not in program
                and all(b'      ' + name.encode().ljust(8) in program for _, name, _ in residents)):
            raise RuntimeError(f'unexpected DOS memory map {program!r} {debug!r}')
        return
    base += EXTENDED
    if first + 1 != psp or summary != base:
        raise RuntimeError(f'{variant} wrong free block or summary {summary!r}')
    # resident data shares the low reservation. verify the entire map,
    # including every gap, with the psp and environment from the client.
    rest = b'\r\n' + row(system * 16, 'MSDOS', 0x2000 - system * 16, 'System Program') + b'\r\n'
    cursor = 0x2000
    for start, name, size in residents:
        if cursor < start:
            rest += row(cursor, 'MSDOS', start - cursor, 'System Data')
        rest += row(start, name, size, 'Data')
        cursor = start + size
    rest += (row(cursor, 'MSDOS', parent * 16 - cursor, 'System Data')
             + row(parent * 16, 'COMMAND', (env - parent) * 16, 'Program')
             + row(env * 16, 'COMMAND', (first - env) * 16, 'Environment')
             + row(first * 16, 'MSDOS', count * 16, '-- Free --') + base)
    expected = {'PROGRAM': common + rest, 'DEBUG': common + devices + driver('A:') + rest}
    if failures := list(reference.differences(variant, expected, {'PROGRAM': program, 'DEBUG': debug})):
        raise RuntimeError('\n'.join(failures))


def exercise(folder, install, residents):
    lines = ['@echo off']
    # the rebuilt release has a void main and leaves 66h in al. bound
    # the observed result from both directions on every call.
    for index in range(2):
        if index:
            lines += install
        lines.append(f'layout>layout{index}')
        for command, name in [('mem', 'SUM'), ('MEM/PrOgRaM', 'MAP'), ('mem /debug', 'DEV')]:
            lines += [f'{command}>{name}{index}', 'if errorlevel 103 echo high>>wrong',
                      'if not errorlevel 102 echo low>>wrong']
    lines.append('echo MEM diagnostics')
    for index, (command, _) in enumerate(ERRORS):
        lines += [f'{command}>E{index}', 'if errorlevel 2 echo high>>wrong',
                  'if not errorlevel 1 echo low>>wrong']
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode('latin1')
    probe = client(folder, 'mem')
    disk = folder / 'source.img'
    variants = reference.PORTS
    if reference.REFERENCE.is_file() and EXE.is_file():
        variants = ('reference', *variants)
    else:
        print('original MEM comparison skipped because the reference floppy or MEM.EXE is absent')
    for variant in variants:
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        if variant == 'reference':
            subprocess.run(['mcopy', '-o', '-i', disk, EXE, '::'], check=True)
        for name, body in (('LAYOUT.COM', probe), ('AUTOEXEC.BAT', batch)):
            subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=body, check=True)
        files = reference.boot(folder, disk, variant)
        if variant != 'reference' and 'MEM.EXE' in files:
            raise RuntimeError(f'{variant} included an original executable')
        if files.get('WRONG') or any(files.get(f'E{i}') != b'' for i in range(len(ERRORS))):
            raise RuntimeError(f'{variant} unexpected exit status or diagnostic on stdout')
        cells = (folder / 'screen').read_bytes()[::2]
        rows = [cells[i:i+80].rstrip() for i in range(0, len(cells), 80)]
        wanted = [b'MEM diagnostics', *(err for _, err in ERRORS), b'commands complete', b'A>']
        if [r for r in rows if r][-len(wanted):] != wanted:
            raise RuntimeError(f'{variant} unexpected diagnostics {rows!r}')
        for i, active in enumerate(([], residents)):
            check_report(variant, files[f'LAYOUT{i}'], files[f'SUM{i}'], files[f'MAP{i}'],
                         files[f'DEV{i}'], active)
        print(f'{variant} passed six MEM reports and {len(ERRORS)} diagnostics with {install}')


def expanded(folder, ramdisk):
    # the system owns 24 conventional pages. freeing handle four must
    # leave a hole in the printed directory without losing later rows.
    handles = {0: ('', 24)}
    if ramdisk:
        handles[1] = ('', 4)
    else:
        handles.update((i, ('', 0)) for i in range(1, 13) if i != 4)
        handles.update({5: ('LOW', 0), 10: ('test', 3), 12: ('EIGHT123', 0)})
    free = (40 - sum(n for _, n in handles.values())) * 16384
    totals = (f'\r\n{655360:10} bytes total EMS memory\r\n'
              f'{free:10} bytes free EMS memory\r\n').encode()
    detail = (b'\r\n  Handle      EMS Name      Size   \r\n  '
              + b'     '.join(b'\xc4' * n for n in (7, 8, 6)) + b'  \r\n')
    for index, (name, count) in handles.items():
        detail += f'{index:8}      {name:8}     {count * 16384:06X}\r\n'.encode()
    expected = {'SUMMARY': totals, 'PROGRAM': totals, 'DEBUG': detail + totals}
    drivers = ['EMM386.SYS 256 M4']
    batch = ['@echo off']
    if ramdisk:
        drivers.append('RAMDRIVE.SYS 64 /A')
    else:
        batch += ['handles', 'if errorlevel 1 echo failed>wrong']
    for command, output in zip(['mem', 'mem /program', 'mem /debug'], expected, strict=True):
        code = 212 if output == 'DEBUG' else 102
        batch += [f'{command}>{output}', f'if errorlevel {code + 1} echo high>>wrong',
                  f'if not errorlevel {code} echo low>>wrong']
    batch.append('echo commands complete')
    disk = folder / 'source.img'
    variants = reference.PORTS
    if all(p.is_file() for p in (reference.REFERENCE, EXE, *(EXE.parent / d.split()[0] for d in drivers))):
        variants = ('reference', *variants)
    else:
        print('original expanded memory comparison skipped because archive files are absent')
    for variant in variants:
        original = variant == 'reference'
        shutil.copyfile(reference.REFERENCE if original else ROOT / 'bin/disk.img', disk)
        if original:
            for name in ['MEM.EXE', *(d.split()[0] for d in drivers)]:
                put(disk, name, (EXE.parent / name).read_bytes())
        if not ramdisk:
            put(disk, 'HANDLES.COM', client(folder, 'mem_ems'))
        put(disk, 'CONFIG.SYS', ''.join(f'DEVICE={d}\r\n' for d in drivers).encode())
        put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(batch) + '\r\n').encode())
        files = reference.boot(folder, disk, variant, reference_ram='16M')
        if files.get('WRONG') or (not original and 'MEM.EXE' in files):
            raise AssertionError((variant, files.get('WRONG')))
        for name, report in expected.items():
            body = files[name].partition(b'largest executable program size\r\n')[2]
            if not body.startswith(report) or (not original and body != report + EXTENDED):
                raise AssertionError((variant, name, body, report))
        print(variant, 'passed three expanded MEM reports with', drivers)


if __name__ == '__main__':
    for ramdisk in (False, True):
        with tempfile.TemporaryDirectory() as name:
            expanded(Path(name), ramdisk)
    # dos rejects append and assign together. check both installations.
    for commands, data in [
            (['graftabl 850>gf', 'assign b=a'], [(0x2000, 'GRAFTABL', 1040), (0x3103, 'ASSIGN', 26)]),
            (['append a:\\'], [(0x3200, 'APPEND', 128)])]:
        with tempfile.TemporaryDirectory() as name:
            exercise(Path(name), commands, data)
