"""dos 4.00 memory managers on a pc with no xma hardware."""
from hashlib import sha256
from pathlib import Path
import shutil
import struct
import tempfile

import reference
from dos_services import client
from ramdrive import details, report
from system import put, screen

XMAEM = [
    b'80386 XMA Emulator Version 1.10',
    b'         (C) Copyright IBM Corporation 1987, 1988  All rights reserved',
    b'80386 XMA Emulator not installed. This system unit',
    b'         is not supported.',
]
XMA2EMS = [
    b'XMA2EMS: Expanded Memory Manager',
    b'(c)Copyright Microsoft Corporation 1988                     All rights reserved',
    b'Cannot find adapter',
    b'Expanded Memory Manager has NOT been installed',
]


def install(variant, drivers, expected, probes=(), ram=None):
    with tempfile.TemporaryDirectory() as td:
        folder = Path(td)
        disk = folder / 'primary.img'
        original = variant == 'reference'
        shutil.copyfile(reference.REFERENCE if original else reference.ROOT / 'bin/disk.img', disk)
        if original:
            for driver in drivers:
                name = driver.split()[0].upper()
                put(disk, name, (reference.REFERENCE.parent / name).read_bytes())
        config = ''.join(f'DEVICE={driver}\r\n' for driver in drivers)
        put(disk, 'CONFIG.SYS', config.encode())
        batch = ['@echo off']
        for name in probes:
            put(disk, name + '.COM', client(folder, 'ems_' + name))
            batch.append(f'{name}>r{name}')
            if name == 'alias':
                batch.append('alias>after')
        batch.append('echo commands complete')
        put(disk, 'AUTOEXEC.BAT', ('\r\n'.join(batch) + '\r\n').encode())
        results = reference.boot(folder, disk, variant, reference_ram=ram)
        lines = screen(folder)[:-2]
        if lines[-len(expected):] != expected:
            raise AssertionError((variant, drivers, lines, expected))
        return results


def xma(variant):
    install(variant, ['XMAEM.SYS'], XMAEM)
    install(variant, ['xma2ems.sys /X:16'], XMA2EMS + [b'Error in CONFIG.SYS line 1'])
    install(variant, ['xmaem.sys', 'XMA2EMS.SYS'], XMAEM + XMA2EMS + [b'Error in CONFIG.SYS line 2'])
    print(variant, 'XMA hardware detection and CONFIG.SYS line numbers passed')


SIZE = b'Size of expanded memory pool adjusted.'
BASE = b'Page Frame Base Address adjusted.'
INVALID = b'Invalid parameter specified.'
ROM = b'WARNING - Option ROM or RAM detected within page frame.'
NO_FRAME = b'EMM386 not installed - unable to set page frame base address.'
SHORT = b'EMM386 not installed - insufficient memory.'
TITLE = [b'MICROSOFT Expanded Memory Manager 386  Version 4.00',
         b'(C) Copyright MICROSOFT Corporation 1988']

# each case captures the chosen size and the page frame observed at boot.
STARTUP = (
    ('', 256, 4, [SIZE, BASE]),
    ('16 M0', 16, 0, [ROM]),
    ('512 M1', 512, 1, [ROM]),
    ('24 M2', 16, 2, [SIZE, ROM]),
    ('257 M3', 256, 3, [SIZE, ROM]),
    ('32 M4', 32, 4, []),
    ('0 M5', 256, 5, [SIZE]),
    ('512 M6', 512, 6, []),
    ('128 M7', 128, 7, [ROM]),
    ('256 M8', 256, 8, [ROM]),
    ('256 M9', 256, 4, [BASE, INVALID]),
    ('128 M4 M1 h0', 128, 4, [INVALID]),
    ('1024 64', 1024, 4, [BASE, INVALID]),
    ('32768 M4', 32768, 4, []),
    ('32769', 256, 4, [SIZE, BASE]),
    ('256 X=D000-DFFF', 256, 4, [BASE, INVALID]),
    ('256 X:D000-D3FF', 256, 5, [BASE]),
    ('256 X:D000-D7FF', 256, 6, [BASE]),
    ('256 M4 X:D000-DFFF', 256, 4, [ROM]),
    ('256 X:D800-DFFF', 0, 0, [NO_FRAME]),
)


def startup(kb, frame, warnings):
    rows = TITLE + warnings
    if kb:
        rows += [b'EMM386 Installed.',
                 f'                   Extended memory allocated:    {kb:5d} KB'.encode(),
                 b'                   System memory allocated:        384 KB',
                 b'                                                 --------',
                 f'                   Expanded memory available:    {kb+384:5d} KB'.encode(),
                 f'                   Page frame base address:      {0xc0000+frame*16384:05X} H'.encode()]
    return rows


# int 67h returns ax, bx, cx and dx after each of 104 requests.
CALLS = '72fb62e1340c6781ebc5d5a9c81162fcbfd2fafba1a8884be1a81ba2fbdc37e5'
# each 104-byte record contains ax through dx, both 32-byte conventional
# buffers and the 32 bytes around a mapped page boundary.
MOVE = '8b17d925ac65757f8a06655ac4d0d6603f993b14685f4b5f41957939caf10172'
# bl and es:di, the first mapped word and the saved user buffer.
SETS = 'cd7578631e4a011cd57e122b43fd0959ab7ea7be0adf3ac3045684b7518aa8a6'
# registers, flags, stack usage, visible bytes and the logical map.
BRANCH = '4011475a30290e98382704b77fcf25994fad2633dfbbfba6465e58faf2a54ede'
# the control test records equality instead of the pit-dependent pair.
CONTROL = 'b9e72eb0c5f9d69f9c579dc1173cb2ccc22cea6334f3e327585596458c604388'
DEVICE = bytes.fromhex(
    '05000000 c0c00000 c0c0 ff000000 ff010000 10000000 10000000 10000000 10000000 '
    '554e4348414e4745442d303132333435 013e0000 413a2f454d4d58585858300000000000 '
    '00c0454d4d5858585830')
# each 504-byte report includes three complete maps and the segment table.
TABLES = {
    '': '988086949e5408ec2b1a527f0f8cef68aa784c718d8ef279eb4d93f6041c3cb2',
    '32 M4': 'd17f938aed9b691faee9f2504c9c8dfbabf46d70266c817a8173644bc105ef5c',
    '512 M1': '62f45fd053d4e107ff579c687753fe094ecac74ee6626b434e3805495901ceeb',
    '256 X:D000-D3FF': '26ab0f4c7ce429718a12a061d3bfedc6b7be9adf837596d2a5766813791f761b',
}
# the second psp finds the named handle and reads both pages before freeing it.
ALIAS = bytes.fromhex(
    '4d53444f53343030 020000001a0001001a00 00000100000001000200 a5126587b6a5a512b6efefcd '
    '000001a1000000000000efcdefcd0000a512a5120100efcd0100a512a51200000100a512a512efcd '
    '01a301a3008b018b')
AFTER = bytes.fromhex('4d53444f53343030 00000000000000000000 a512efcd0300a512000001a0')


def expanded_disk(variant):
    # clamp to available pages before rounding a partial request up.
    for request, kb, second in [(17, 32, 0), (257, 256, 0), (64, 64, 32), (256, 256, 64)]:
        drivers = ['EMM386.SYS 256 M4', f'RAMDRIVE.SYS {request} /A']
        geometry = (kb, 512, 64, 1, 2 if kb == 256 else 1, 0)
        rows = details('C', geometry)
        extra = 0
        if second:
            drivers.append(f'RAMDRIVE.SYS {second} /A')
            if kb == 256:
                rows.extend([rows[0][:-2] + 'D:', 'RAMDrive: Insufficient memory'])
            else:
                extra = second // 16
                rows.extend(details('D', (second, 512, 64, 1, 1, 0)))
        results = install(variant, drivers, startup(256, 4, []) + [s.encode() for s in rows],
                          ['disk'], '16M')
        pages = kb // 16
        expected = struct.pack('<9H', 16-pages-extra, 40, 3 if extra else 2, 0, 24, 1, pages,
                               2 if extra else 65535, extra or 65535)
        expected += report(3, geometry)[34:67] + struct.pack('<HH', 0x5612, 0xdace)
        if results.get('RDISK') != expected:
            raise AssertionError((variant, drivers, results.get('RDISK'), expected))
    print(variant, 'four RAMDrive /A installations and both directions of raw sector aliasing passed')


def startup_cases(variant):
    largest = 32768
    if variant == 'native':
        # Multiboot bss_end_addr includes both stacks. With the larger O0
        # image QEMU leaves 1896 complete frames, including the low pools.
        with (reference.ROOT / 'bin/native.bin').open('rb') as kernel:
            end = struct.unpack_from('<I', kernel.read(32), 24)[0]
        if end == 0x4c00000:
            largest = 30336
    for options, kb, index, warnings in STARTUP:
        if kb > largest:
            yield options, 0, index, [SHORT]
            yield f'{largest + 16} M4', 0, index, [SHORT]
            yield f'{largest} M4', largest, index, []
        else:
            yield options, kb, index, warnings


def emm386(variant):
    cases = tuple(startup_cases(variant))
    for options, kb, index, warnings in cases:
        # the original vdminit.asm maps only the first 16 mib. on larger
        # machines dos still reports map success, but the windows may
        # retain rom or zero bytes. keep live alias tests on 16 mib.
        probes = []
        if not options:
            probes.append('calls')
        if options in TABLES:
            probes.append('tables')
        if not options:
            probes.append('alias')
        if kb == 32 or (kb in (30336, 32768) and variant != 'reference'):
            probes.append('max')
        result = install(variant, [('EMM386.SYS ' + options).strip()],
                         startup(kb, index, warnings), probes,
                         '16M' if 'alias' in probes or kb == 32 else None)
        for probe in probes:
            data = result.get('R' + probe.upper(), b'')
            if probe == 'calls':
                valid = len(data) == 840 and sha256(data).hexdigest() == CALLS
            elif probe == 'tables':
                valid = len(data) == 504 and sha256(data).hexdigest() == TABLES[options]
            elif probe == 'alias':
                valid = data == ALIAS and result.get('AFTER') == AFTER
            else:
                pages = kb // 16
                valid = data == struct.pack('<4H', pages, pages+24, pages, 0)
            if not valid:
                raise AssertionError((variant, options, probe, data.hex(), result.get('AFTER')))
    moves = install(variant, ['EMM386.SYS 256 M4'], startup(256, 4, []), ['move'], '16M')
    data = moves.get('RMOVE', b'')
    if len(data) != 47 * 104 or sha256(data).hexdigest() != MOVE:
        raise AssertionError((variant, 'region transfers', len(data), data[1::104].hex()))
    print(variant, 'passed 47 EMM386 moves, exchanges and error cases')
    registers = install(variant, ['EMM386.SYS 256 M4'], startup(256, 4, []), ['sets'], '16M')
    data = registers.get('RSETS', b'')
    if len(data) != 51 * 16 or sha256(data).hexdigest() != SETS:
        raise AssertionError((variant, 'alternate maps', len(data), data[1::16].hex()))
    print(variant, 'passed 51 alternate register set cases')
    calls = install(variant, ['EMM386.SYS 256 M4'], startup(256, 4, []), ['branch'], '16M')
    data = calls.get('RBRANCH', b'')
    if len(data) != 17 * 24 or sha256(data).hexdigest() != BRANCH:
        raise AssertionError((variant, 'mapped branches', len(data), data.hex()))
    print(variant, 'passed 17 mapped call and jump cases')
    state = install(variant, ['EMM386.SYS 256 M4'], startup(256, 4, []), ['control', 'device'], '16M')
    data = state.get('RCONTROL', b'')
    if len(data) != 164 or sha256(data).hexdigest() != CONTROL or state.get('RDEVICE') != DEVICE:
        raise AssertionError((variant, 'OS/E controls or EMMXXXX0', data.hex(), state.get('RDEVICE')))
    print(variant, 'passed EMMXXXX0 character operations and OS/E controls')
    install(variant, ['EMM386.SYS 256 M4', 'EMM386.SYS'],
            startup(256, 4, []) + TITLE + [b'EMM386 already installed.'], ram='16M')
    print(variant, len(cases), 'EMM386 setups, 104 register reports, four maps and aliases passed')


if __name__ == '__main__':
    if reference.REFERENCE.exists() and all((reference.REFERENCE.parent / d).is_file()
                                            for d in ('XMAEM.SYS', 'XMA2EMS.SYS')):
        xma('reference')
    else:
        print('original XMA driver comparison skipped')
    for port in reference.PORTS:
        xma(port)
    if reference.REFERENCE.exists() and (reference.REFERENCE.parent / 'EMM386.SYS').is_file():
        emm386('reference')
        if (reference.REFERENCE.parent / 'RAMDRIVE.SYS').is_file():
            expanded_disk('reference')
        else:
            print('original expanded RAMDrive comparison skipped')
    else:
        print('original EMM386 comparison skipped')
    for port in reference.PORTS:
        emm386(port)
        expanded_disk(port)
