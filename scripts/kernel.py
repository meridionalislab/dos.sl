"""Build the native kernel and verify the linked strict memory report."""

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

from statics import HEADER, write_statics

BOOT = Path('bin/boot-native')


def check_report(report):
    records = [json.loads(line) for line in report.read_text().splitlines()]
    summary, = [r['memory_summary'] for r in records if 'memory_summary' in r]
    obligations = [r['memory_obligation'] for r in records if 'memory_obligation' in r]
    if (not summary['link_complete'] or summary['pending_link']
            or summary['status'] != 'assumed'
            or any(summary[k] for k in ('errors', 'boundaries', 'blocked', 'unvisited',
                                        'assertions', 'logical_axioms', 'foreign_contracts',
                                        'truncated', 'allocation_failures'))
            or len(obligations) != summary['platform_facts']
            or summary['external'] != len(obligations)
            or len({item['id'] for item in obligations}) != len(obligations)
            or any(item['disposition'] != 'external' for item in obligations)):
        raise SystemExit(f'incomplete strict DOS check in {report}')

    boot, = [item for item in obligations if item['operation'] == 'x86-boot-transition']
    expected = boot['expected']
    if (boot['binding'] != 'boot32' or expected['target'] != 'kernel64'
            or expected['code_selector'] != 8 or expected['data_selector'] != 16
            or expected['source_stack'] != 'bootstrap' or expected['target_stack'] != 'kernel'
            or expected['gdt'] != 'dos_gdt' or expected['page_tables'] != 'dos_pages'
            or len(boot['dependent_sites']) != 10 or boot['observed']['bytes'] != 12288):
        raise SystemExit('incomplete boot transition check')
    for item in obligations:
        if item['operation'] in ('memory-region', 'device-region'):
            span = item['expected']
            if span['base'] + span['bytes'] > 0x6000000:
                raise SystemExit(f'{item["binding"]} extends beyond the 96 MiB boot map')
    return boot, obligations


def describe(image, compiler, profile, boot, obligations):
    def digest(path):
        return hashlib.sha256(path.read_bytes()).hexdigest()

    def location(site):
        source = site['range']
        path = source['file']
        line = source['start']['line']
        return f'[{path} line {line}](../../{path}#L{line})'

    layout = json.loads(image.with_suffix('.bin.map.json').read_text())
    stacks = [s for s in layout['sections'] if s['name'].startswith('.slang.stack.')]
    report = ['# Native DOS memory verification', '',
              f'Slang `{profile} --strict-kernel --metal` completed the link with status **assumed**.',
              f'The platform must satisfy {len(obligations)} external obligations.',
              'The compiler reported zero errors, unsafe boundaries, blocked or unvisited checks,',
              'foreign contracts, assertions and logical axioms.', '',
              f'- Kernel SHA-256 `{digest(image)}`',
              f'- Compiler SHA-256 `{digest(Path(shutil.which(compiler)))}`',
              '- [Compiler JSON Lines report](obligations.jsonl)', '',
              '## Boot transition', '',
              'The loader must enter privileged 32-bit protected mode with paging disabled.',
              'EAX must contain Multiboot magic `0x2badb002` and EBX must point to a valid record.',
              boot['action'], 'The initial identity map covers 48 consecutive 2 MiB pages.', '',
              f'- GDT at `{boot["observed"]["gdt_address"]:#x}`, code selector 8 and data selector 16',
              f'- Page tables at `{boot["observed"]["run_address"]:#x}`']
    for index, name in enumerate(('bootstrap', 'kernel')):
        slot, = [s for s in stacks if s['name'] == f'.slang.stack.{index}']
        base = int(slot['address'], 0)
        report.append(f'- `{name}` stack from `{base:#x}` to `{base + slot["memory_bytes"]:#x}` exclusive')
    report.extend(['', '| Entry | Checked operation | Source |', '|---|---|---|'])
    for site in boot['dependent_sites']:
        report.append(f'| {site["function"]} | `{site["operation"]}` | {location(site)} |')
    for kind, title in [('external-storage', 'Linked boot data'), ('memory-region', 'Memory regions'),
                        ('device-region', 'Device regions'),
                        ('io-port', 'I/O ports')]:
        group = [item for item in obligations if item['operation'] == kind]
        if not group:
            continue
        ports = kind == 'io-port'
        columns = 'Port | Width (bits)' if ports else 'Base | Bytes | Alignment'
        rule = '|---|---|---|---|---|' if ports else '|---|---|---|---|---|---|'
        report.extend(['', f'## {title}', '', group[0]['action'], '',
                       f'| Binding | {columns} | Access | Declaration |', rule])
        for item in sorted(group, key=lambda x: x['expected'].get('base', 0)):
            span = item['expected']
            base = span['base'] if 'base' in span else item['observed']['run_address']
            size = 8 * span['bytes'] if ports else f'{span["bytes"]} | {span["alignment"]}'
            report.append(f'| `{item["binding"]}` | `{base:#x}` | {size} | '
                          f'{span["access"]} | {location(item)} |')
    return '\n'.join(report) + '\n'


def build(compiler, profile, source):
    # Full -O0 code needs more room below the two stacks. Only complete
    # frames backed by the loader's RAM count enter the high EMS pool.
    high = 0x4c00000 if profile == '-O0' else 0x4800000
    limit = min(high + 1424 * 16384, 0x6000000)
    size = limit - high
    (BOOT / 'layout.sl').write_text(
        HEADER + '(macro with-high-memory (syntax-rules () '
        f'((_ form) (form {high:#x} {limit:#x} {size:#x} {size // 8}))))\n')
    write_statics(BOOT / 'statics.sl')
    image = BOOT / 'native.bin'
    args = [compiler, profile, '--strict-kernel', '--metal', '--generic-cpu', '--diag-format=json',
            '--link-arg', BOOT / 'msboot.o', source, '-o', image]
    run = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    report = BOOT / 'obligations.jsonl'
    attempt = BOOT / 'last-build.jsonl'
    attempt.write_text(run.stdout)
    if run.returncode != 1:
        for line in run.stdout.splitlines():
            if '"memory_obligation"' not in line:
                print(line, file=sys.stderr)
        raise SystemExit(f'native build failed (Slang status {run.returncode}), see {attempt}')
    boot, obligations = check_report(attempt)
    text = describe(image, compiler, profile, boot, obligations)
    for path in (image, image.with_suffix('.bin.map.json')):
        path.replace(BOOT.parent / path.name)
    attempt.replace(report)
    (BOOT / 'verification.md').write_text(text)
    print(f'Strict DOS linked with {len(obligations)} external obligations in {report}')
    print(boot['action'])


if __name__ == '__main__':
    build(*sys.argv[1:])
