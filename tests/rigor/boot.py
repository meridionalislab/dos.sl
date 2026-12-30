"""Observe the native Multiboot transition in QEMU using a local GDB socket."""

import json
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import time

from images import ROOT, guest_ram, receive


def check_pages(data, base):
    expected = [0] * 1536
    expected[0], expected[512] = base + 4099, base + 8195
    for page in range(48):
        expected[1024 + page] = page * 0x200000 + 0x83
    for index, (actual, wanted) in enumerate(zip(struct.unpack('<1536Q', data), expected)):
        # Hardware may set accessed bits and dirty leaf pages.
        flags = 0 if not wanted else (0x20 if index < 1024 else 0x60)
        if actual & ~flags != wanted:
            raise RuntimeError(f'page table entry {index} contains {actual:#x}, expected {wanted:#x}')


def registers(text):
    return {name: int(value, 16) for name, value in
            re.findall(r'\b([A-Z][A-Z0-9]*) *= *([0-9a-fA-F]+)\b', text)}


def sample(folder, commands, count):
    endpoint = folder / 'gdb'
    for _ in range(100):
        if endpoint.exists():
            break
        time.sleep(0.02)
    commands = ['set confirm off', 'set architecture i386:x86-64', f'target remote {endpoint}',
                *commands, 'detach']
    script = folder / 'commands'
    script.write_text('\n'.join(commands) + '\n')
    result = subprocess.run(['gdb', '-nx', '-q', '-batch', '-x', script], text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
    states = result.stdout.split('CPU#0')[1:]
    if result.returncode or len(states) != count:
        raise RuntimeError(result.stdout)
    return [registers(state) for state in states]


def verify(folder):
    layout = json.loads((ROOT / 'bin/native.bin.map.json').read_text())
    entries = {item['name']: item['address'] for item in layout['functions']}
    stacks = {s['name']: int(s['address'], 0) + s['memory_bytes'] for s in layout['sections']}
    records = (ROOT / 'bin/boot-native/obligations.jsonl').read_text().splitlines()
    boot, = [f for row in records if (f := json.loads(row).get('memory_obligation'))
             and f['operation'] == 'x86-boot-transition']
    pages = boot['observed']['run_address']
    ram = guest_ram('native')
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', ram,
            '-object', f'memory-backend-file,id=ram,size={ram},mem-path={folder}/ram,share=on',
            '-machine', 'memory-backend=ram', '-kernel', ROOT / 'bin/native.bin',
            '-initrd', ROOT / 'bin/disk.img', '-display', 'none', '-nic', 'none', '-no-reboot',
            '-serial', 'stdio', '-monitor', 'none', '-S', '-gdb', f'unix:{folder}/gdb,server=on,wait=off']
    with subprocess.Popen(args, stdout=subprocess.PIPE) as guest:
        try:
            commands = []
            for name in ('boot32', 'kernel64'):
                # Both prologues disable interrupts, clear DF and load the stack.
                commands.extend([f'hbreak *{entries[name]}', 'continue', 'delete breakpoints',
                                 'monitor info registers', 'stepi 3', 'monitor info registers'])
            commands.append(f'monitor pmemsave {pages:#x} 12288 "{folder}/tables"')
            start, protected, target, long_mode = sample(folder, commands, 4)
            assert start['EIP'] == int(entries['boot32'], 0) and start['EAX'] == 0x2badb002
            assert start['CPL'] == 0 and start['CR0'] & 0x80000001 == 1
            assert protected['ESP'] == stacks['.slang.stack.0'] and not protected['EFL'] & 0x600
            assert target['RIP'] == int(entries['kernel64'], 0) and target['CS'] == 8
            assert (target['RDI'], target['RSI']) == (start['EAX'], start['EBX'])
            assert target['CR0'] & 0x80000001 == 0x80000001 and target['CR3'] == pages
            assert target['CR4'] & 0x20 and target['EFER'] & 0x500 == 0x500
            assert target['GDT'] == boot['observed']['gdt_address']
            assert long_mode['RSP'] == stacks['.slang.stack.1'] and not long_mode['RFL'] & 0x600
            print(f'boot32 at {entries["boot32"]}, Multiboot record at {start["EBX"]:#x}, '
                  f'ESP {protected["ESP"]:#x}, CR0 {start["CR0"]:#x}')
            print(f'kernel64 at {entries["kernel64"]}, RSP {long_mode["RSP"]:#x}, '
                  f'CR3 {pages:#x}, CR4 {target["CR4"]:#x}, EFER {target["EFER"]:#x}')
            check_pages((folder / 'tables').read_bytes(), pages)
            receive(guest, b'A>')
            prompt, = sample(folder, ['monitor info registers'], 1)
            assert prompt['CS'] == 8 and prompt['DS'] == prompt['ES'] == prompt['SS'] == 16
            assert prompt['CR3'] == pages and prompt['GDT'] == target['GDT']
            with (folder / 'ram').open('rb') as memory:
                memory.seek(pages)
                check_pages(memory.read(12288), pages)
                memory.seek(start['EBX'] + 8)
                upper, = struct.unpack('<I', memory.read(4))
                memory.seek(0x9e53b4)
                capacity, = struct.unpack('<I', memory.read(4))
                top = min(0x6000000, (upper + 1024) * 1024)
                assert capacity == min(2048, 432 + 192 + (top - long_mode['RSP']) // 16384)
            print(f'At the DOS prompt CS=8, DS=ES=SS=16, {capacity} backed EMS frames.')
            print('All 1536 entries matched at long-mode entry and the DOS prompt.')
        finally:
            guest.terminate()
            guest.wait(timeout=5)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        verify(Path(work))
