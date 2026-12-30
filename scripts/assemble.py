#!/usr/bin/env python3
"""resolve assembly operands with two passes through slangas"""

from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "bin"
SOURCE = ROOT / "asm"
REFERENCE = re.compile(r"(?<=[\s\[(])@([a-z][a-z0-9_]*)(?=[\s\])])")
LINK = re.compile(r'\(link u32 \(address "([a-z][a-z0-9_]*)"\)\)')
EXPORT = re.compile(r'\(link-name "([a-z][a-z0-9_]*)"\)')
ORIGINS = {'shell': 0x200000, 'guest': 0x280000, 'utility': 0x300000}
UNIT_SIZE = 0x80000
DATA = re.compile(r'^\(static [^\n]+\(link-name "([a-z][a-z0-9_]*)"\)', re.MULTILINE)


def assemble(source, names, addresses, stem):
    path = OUT / f"{stem}.sl"
    output = OUT / f"{stem}.bin"
    path.write_text(REFERENCE.sub(lambda m: hex(addresses[m[1]]), source))
    assembler = os.environ.get("SLANGAS", OUT / "tools/slangas")
    result = subprocess.run([assembler, "--raw", "-o", output, path])
    if result.returncode != 1:
        raise SystemExit(f"slangas failed on {path}")

    layout = json.loads(output.with_suffix(".bin.map.json").read_text())
    base = int(layout["base"], 0)
    section = next(s for s in layout["sections"] if s["name"] == ".symbols")
    offset = int(section["load_address"], 0) - base
    data = output.read_bytes()
    values = struct.unpack_from(f"<{len(names)}I", data, offset)
    result = dict(zip(names, values, strict=True))
    for fn in layout["functions"]:
        result[fn["name"]] = int(fn["address"], 0)
    return result


# the pinned tool resolves the complete data table in one assembly.
# preserve the two address passes across all three fixed-size units.
UTILITY = ('utility append attrib backup chkdsk comp diskcopy edlin exe2bin fc '
           'format label mem recover replace select sort sys tree xcopy').split()
GUEST = ('guest cpu arena bios blocks compat cooked decimal devices dos drive driver emm386 ems ems-branch ems-move errors exec extended '
         'debug-assemble debug-code debug-input debug-run '
         'fcb frames handles integer ioctl loader move open prefix process records resident search shift '
         'serial smartdrv stack strings transfer').split()


def unit_source(source):
    # slangas resolves local links. a command table entry naming another
    # unit must use exactly the same two-pass addresses as its code does.
    local = set(EXPORT.findall(source))
    return LINK.sub(lambda m: m[0] if m[1] in local else '@' + m[1], source)


def resolve_units(units, references, addresses, stem):
    def resolve(item):
        unit, source = item
        names = sorted(references.intersection(DATA.findall(source)))
        links = ' '.join(f'(link u32 (address "{name}"))' for name in names)
        table = (f'\n(static symbols (Array u32 {len(names)}) (declare (section ".symbols") (used))'
                 f' (arr ({links})))\n')
        return assemble(source + table, names, addresses, f'{stem}-{unit}')

    combined = {}
    with ThreadPoolExecutor(max_workers=len(units)) as pool:
        for result in pool.map(resolve, units.items()):
            if duplicate := combined.keys() & result.keys():
                raise SystemExit('duplicate assembly names ' + ', '.join(sorted(duplicate)))
            combined.update(result)
    if missing := references.difference(combined):
        raise SystemExit('unresolved assembly references ' + ', '.join(sorted(missing)))
    return combined


def main():
    OUT.mkdir(exist_ok=True)
    modules = {path.stem: path.read_text() for path in sorted(SOURCE.glob("*.sl")) if path.name != "image.sl"}
    guest = '\n'.join(modules.pop(name) for name in GUEST)
    utility = '\n'.join(modules.pop(name) for name in UTILITY)
    command = modules.pop('command')
    shell = '\n'.join([modules.pop('boot'), command, *modules.values()])
    units = {'shell': unit_source(shell), 'guest': unit_source(guest),
             'utility': unit_source(utility)}
    references = {name for source in units.values() for name in REFERENCE.findall(source)}
    # every address in the identity map fits the same immediate width.
    provisional = dict.fromkeys(references, 0x200000)
    addresses = resolve_units(units, references, provisional, 'asm-layout')
    if resolve_units(units, references, addresses, 'asm') != addresses:
        raise SystemExit('assembly addresses changed during the second pass')

    # preserve the physical addresses chosen by slangas. reject any gap
    # large enough to overwrite the shared wrapper or its stacks.
    payload = bytearray()
    for unit, origin in ORIGINS.items():
        image = OUT / f'asm-{unit}.bin'
        layout = json.loads(image.with_suffix('.bin.map.json').read_text())
        offset = origin - ORIGINS['shell']
        data = image.read_bytes()
        if (int(layout['base'], 0) != origin or offset < len(payload)
                or not 0 < len(data) <= UNIT_SIZE):
            raise SystemExit(f'invalid assembly placement for {unit}')
        payload.extend(bytes(offset - len(payload)))
        payload.extend(data)
    if addresses['dos'] != 0x200000:
        raise SystemExit('assembly payload does not start at dos')
    # verify both local and cross-unit pointers in the final command table.
    table = command.split('(static handlers (Array u32 ', 1)[1].split('\n(', 1)[0]
    count = int(table.split(')', 1)[0])
    offset = addresses['handlers'] - ORIGINS['shell']
    expected = tuple(addresses[name] for name in LINK.findall(table))
    if struct.unpack_from(f'<{count}I', payload, offset) != expected:
        raise SystemExit('assembly command table changed at link time')
    (OUT / 'asm.bin').write_bytes(payload)


if __name__ == "__main__":
    main()
