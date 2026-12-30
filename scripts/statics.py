"""Assign DOS handles to named Slang strings and byte buffers.

These numbers never become machine addresses. The high part selects a
static, the low 14 bits select a byte. A gap after each object prevents
a one-past access from reaching the next object. Slang checks each at.
"""

from pathlib import Path
import re

SLOT = 1 << 14
BASE = 0x6000000
HEADER = '; Copyright (c) 2026 David Lucius Severus\n\n'


def catalogue():
    # Keep the source of each capacity and mutability declaration in Slang.
    # Only array objects passed to addr need a handle. CPU and disk state
    # stay private. word-is also takes the address of a named string.
    paths = sorted(p for p in Path('src').rglob('*.sl') if 'proofs' not in p.parts)
    code = '\n'.join(p.read_text() for p in [*paths, Path('asm/glyphs.sl')])
    addressed = set(re.findall(r'\((?:addr|word-is [^()\s]+) ([^()\s]+)\)', code))
    pattern = r'^\(static (\S+) \((Str|Array u8) (\d+)\)(.*)$'
    items = {}
    for key, kind, count, decl in re.findall(pattern, code, re.M):
        if key not in addressed:
            continue
        if key in items or not 0 < int(count) < SLOT:
            raise SystemExit(f'invalid DOS static {key}')
        items[key] = (kind, int(count), '(mutable)' in decl)
    return list(items.items())


def write_statics(path):
    items = catalogue()
    lines = []
    # syntax-rules accepts at most 32 cases, including the continuation.
    for start in range(0, len(items), 30):
        names = [name for name, _ in items[start:start + 30]]
        macro = f'addr-{start}' if start else 'addr'
        lines.append(f'(macro {macro} (syntax-rules ({" ".join(names)})')
        for index, name in enumerate(names, start):
            lines.append(f'  ((_ {name}) {BASE + index * SLOT:#x})')
        if start + 30 < len(items):
            lines.append(f'  ((_ other) (addr-{start + 30} other))')
        lines.append('))')

    # Grouping keeps the flow graph for each byte lookup small.
    readers, writers = [], []
    for start in range(0, len(items), 64):
        group = start // 64
        readers.append(f'    ({group} (read-bank-{group} (ash p -14) (& p 16383)))')
        lines.append(f'(fn read-bank-{group} ((key i64) (i i64)) -> i64 (declare (noinline)) (case key')
        for index, (name, (kind, count, mutable)) in enumerate(items[start:start + 64], start):
            read = f'(at {name} i)'
            if kind != 'Str':
                read = f'(->i64 {read})'
            guard = f'(and (>= i 0) (< i {count}))'
            lines.append(f'  ({index} (? {guard} {read} 0))')
            if mutable:
                writers.append(f'    ({index} (when {guard} (at {name} i (->u8 (& v 255)))) 0)')
        lines.append('  (otherwise 0)))')
    lines.extend(['(fn bank-read ((p i64)) -> i64 (declare (noinline))',
                  '  (case (ash p -20)', *readers, '    (otherwise 0)))',
                  '(fn bank-write ((p i64) (v i64)) -> i64 (declare (noinline))',
                  '  (auto i (& p 16383))', '  (case (ash p -14)', *writers, '    (otherwise 0)))'])
    path.write_text(HEADER + '\n'.join(lines) + '\n')
