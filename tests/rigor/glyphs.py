"""check the resident graphics tables through the guest interrupt interface"""

from hashlib import sha256
from pathlib import Path
import shutil
import subprocess
import tempfile

import reference
from graftabl import active, previous
from images import ROOT, client_bytes

# digests include the page number and padded name after the last scanline
TABLES = {
    437: 'ac2edf261ba88e54720cd0849ed2d14c2e999a997098d83d7d3b97e952326c70',
    850: '1320889adcf0fead5902f9122d6b31e2ef59cef7bc6391629ec61a15cef099ef',
    860: '28012838079decc753c981e627b11526541435a46ed89b3c22e813025418dbe8',
    863: 'a8365889f0c933d7e114a54a5af336ee7ffd2c52e7ae334034b76409d3aabff4',
    865: 'dd9aa755fec78b0b2ee1e632bc2149d670b0c6dba9442f1cc85d28bf3604828b',
}


def exercise(folder):
    lines = ['@echo off', 'glyphs>rom.bin', 'if errorlevel 8 echo failed>>bad',
             'if errorlevel 7 echo absent>before']
    reports = {}
    outputs = {'BAD': b'', 'BEFORE': b'absent\r\n'}
    for page in TABLES:
        lines += [f'graftabl {page}', f'glyphs>g{page}.bin', 'if errorlevel 1 echo failed>>bad']
        reports[f'G{page}.BIN'] = page

    # the final padding byte and the address are part of the resident identity
    for cmd, page in [('m', 865), ('v', 437)]:
        lines += [f'glyphs {cmd}', 'if errorlevel 1 echo failed>>bad', f'graftabl /sta>{cmd}.sta',
                  'if errorlevel 3 echo failed>>bad', f'if errorlevel 2 echo custom>{cmd}.rc',
                  f'graftabl {page}>{cmd}.out', 'if errorlevel 2 echo failed>>bad',
                  f'if errorlevel 1 echo replaced>>{cmd}.rc',
                  f'glyphs>{cmd}.bin', 'if errorlevel 1 echo failed>>bad']
        name = cmd.upper()
        reports[name + '.BIN'] = page
        outputs[name + '.STA'] = active('Non-standard')
        outputs[name + '.OUT'] = previous('Non-standard') + active(page)
        outputs[name + '.RC'] = b'custom\r\nreplaced\r\n'
    lines.append('echo commands complete')
    batch = ('\r\n'.join(lines) + '\r\n').encode()
    baseline = {}
    compare = reference.REFERENCE.is_file()
    for variant in (('reference', *reference.PORTS) if compare else reference.PORTS):
        disk = folder / 'input.img'
        shutil.copyfile(reference.REFERENCE if variant == 'reference' else ROOT / 'bin/disk.img', disk)
        for name, data in [('GLYPHS.COM', client_bytes('glyphs')), ('AUTOEXEC.BAT', batch)]:
            subprocess.run(['mcopy', '-o', '-i', disk, '-', '::' + name], input=data, check=True)
        files = reference.boot(folder, disk, variant)
        found = {name: data for name, data in files.items() if name in outputs}
        errors = list(reference.differences(variant, outputs, found))
        for name, page in reports.items():
            data = files.get(name, b'')
            if len(data) != 1040 or sha256(data).hexdigest() != TABLES[page]:
                errors.append(f'{variant} unexpected table {name} length {len(data)} digest {sha256(data).hexdigest()}')
            if data != baseline.setdefault(page, data):
                errors.append(f'{variant} different guest bytes for {page}')
        # the video rom may supply a different font or no table at all
        font = files.get('ROM.BIN')
        if font is None or len(font) not in (0, 1024) or font != baseline.setdefault('rom', font):
            errors.append(f'{variant} unexpected font before installation')
        if errors:
            raise RuntimeError('\n'.join(errors))
        print(f'{variant} passed five resident graphics tables and both repairs')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
