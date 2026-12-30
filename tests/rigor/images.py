"""exercise the two kernels and inspect the private disk after shutdown"""

import os
from pathlib import Path
import select
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
SEED = bytes(range(256)) * 11 + b'tail'


def guest_ram(variant):
    # the native image and its multiboot module occupy the 64–96 mib window.
    return '64M' if variant == 'reference' else '96M'


def client_file(name):
    return name + ('.exe' if name in ('high', 'small') else '.com')


def client_bytes(name):
    obj = ROOT / f'bin/{name}.o'
    recipe = ROOT / 'tests/rigor/check.duck'
    source = ROOT / f'tests/rigor/{name}.asm'
    if not obj.exists() or obj.stat().st_mtime_ns < max(recipe.stat().st_mtime_ns, source.stat().st_mtime_ns):
        subprocess.run(['chef', 'batch', '--wait', 'tests/rigor/check.duck'], cwd=ROOT, check=True)
    return subprocess.check_output(['objcopy', '-O', 'binary', '-j', '.text', obj, '/dev/stdout'])


def receive(process, suffix):
    deadline = time.monotonic() + 10
    data = b''
    while not data.endswith(suffix):
        if not select.select([process.stdout], [], [], max(0, deadline - time.monotonic()))[0]:
            raise RuntimeError(f'timeout waiting for {suffix!r} after {data!r}')
        chunk = os.read(process.stdout.fileno(), 4096)
        if not chunk:
            raise RuntimeError(f'guest stopped after {data!r}')
        data += chunk
    return data


def boot(folder, disk, cases, variant):
    memory = folder / 'ram'
    debug = folder / 'debug'
    args = ['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64', '-m', guest_ram(variant),
            '-object', f'memory-backend-file,id=ram,size={guest_ram(variant)},mem-path={memory},share=on',
            '-machine', 'memory-backend=ram', '-kernel', ROOT / f'bin/{variant}.bin',
            '-initrd', disk, '-display', 'none', '-serial', 'stdio', '-monitor', 'none',
            '-nic', 'none', '-no-reboot', '-debugcon', f'file:{debug}']
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE) as guest:
        try:
            welcome = receive(guest, b'A>' if cases else b'Invalid media type\r\n')
            if b'Microsoft(R) MS-DOS(R) Version 4.00' not in welcome:
                raise RuntimeError(f'bad banner {welcome!r}')
            if cases and not welcome.endswith(b'Startup\r\nA>'):
                raise RuntimeError(f'bad startup {welcome!r}')
            transcript = welcome
            for line, expected in cases:
                guest.stdin.write(line + b'\r')
                guest.stdin.flush()
                result = receive(guest, b'\r\nA>')
                if result != line + b'\r\n' + expected + b'A>':
                    raise RuntimeError(f'command {line!r} returned {result!r}')
                transcript += result
            # the uart can wake the host before the following debug port write
            deadline = time.monotonic() + 2
            while debug.stat().st_size < len(transcript) and time.monotonic() < deadline:
                time.sleep(0.005)
        finally:
            guest.terminate()
            guest.wait(timeout=5)
    if debug.read_bytes() != transcript:
        raise RuntimeError(f'debug and serial transcripts differ {debug.read_bytes()[-80:]!r} {transcript[-80:]!r}')
    with memory.open('rb') as guest:
        guest.seek(0x1000000)
        return guest.read(disk.stat().st_size)


def exercise(folder, variant):
    disk = folder / 'test.img'
    disk.write_bytes((ROOT / 'bin/disk.img').read_bytes())
    # create fragmented free space and a source with a partial last sector
    for name, source in [('GAP.BIN', b'gap'), ('SEED.BIN', SEED), ('EMPTY.BIN', b''),
                         ('STOP.TXT', b'abc\r\n\x1anot printed'), ('LOOP.COM', b'\xeb\xfe'),
                         ('BAD.EXE', b'MZ'), ('SHORT.COM', b'\xba\x00'),
                         ('AUTOEXEC.BAT', b'@ECHO Startup\r\n'),
                         ('CODE.COM', bytes.fromhex('b8074ccd21'))]:
        subprocess.run(['mcopy', '-i', disk, '-', '::' + name], input=source, check=True)
    subprocess.run(['mattrib', '-i', disk, '+r', '::SEED.BIN'], check=True)
    clients = ['high', 'small', 'tables', 'process', 'services', 'cooked']
    if variant == 'native':
        clients.extend(['bindings', 'drives', 'bios', 'shortcon'])
    for c in clients:
        subprocess.run(['mcopy', '-i', disk, '-', '::' + client_file(c).upper()], input=client_bytes(c), check=True)
    if variant == 'native':
        subprocess.run(['mcopy', '-i', disk, '-', '::ABC.TXT'], input=b'ABC', check=True)
        subprocess.run(['mcopy', '-i', disk, '-', '::KEYS.TXT'], input=b'a\tb\r\nxy\r\n', check=True)
        batch = (b'@echo off\r\nif exist README.TXT goto ok\r\necho wrong\r\n'
                 b':ok\r\necho %1\r\nshift\r\necho %1\r\necho on\r\n')
        subprocess.run(['mcopy', '-i', disk, '-', '::PARAMS.BAT'], input=batch, check=True)
    reference = Path(os.environ.get('DOSROOT', '/code/Git/ms-dos/v4.0/src')) / 'TOOLS'
    upstream = variant == 'native' and reference.is_dir()
    if upstream:
        for tool in ('ATTRIB.EXE', 'CONVERT.EXE', 'EXE2BIN.EXE'):
            subprocess.run(['mcopy', '-i', disk, reference / tool, '::' + tool], check=True)
    original = disk.read_bytes()
    invalid = b'Invalid program format\r\n'
    copied = b'        1 File(s) copied\r\n'
    cases = [
        (b'code', b''), (b'if errorlevel 8 echo high', b''),
        (b'if errorlevel 7 echo matched', b'matched\r\n'),
        (b'high.exe', b'Relocation passed\r\n'), (b'small.exe', b'Maximum passed\r\n'),
        (b'tables', b'Jobs passed\r\n'),
        (b'hello', b'Hello from a DOS program\r\n'),
        (b'if errorlevel 1 echo failed', b''),
        (b'readfile.exe', b'MS-DOS 4.00 on AMD64\r\n'),
        (b'demo', b'Batch file running\r\n\r\nMS-DOS Version 4.00\r\n'),
        (b'loop.com', invalid), (b'bad.exe', invalid), (b'short.com', invalid),
        (b'type STOP.txt', b'abc\r\n'),
        (b'del seed.bin', b'Access denied\r\n'), (b'del gap.bin', b''),
        (b'copy seed.bin clone.bin', copied), (b'ren clone.bin result.bin', b''),
        (b'copy empty.bin zero.bin', b'        0 File(s) copied\r\n'),
        (b'type zero.bin', b'File not found - ZERO.BIN\r\n'),
        (b'vol', b'\r\n Volume in drive A is MSDOS\r\n Volume Serial Number is 1234-ABCD\r\n'),
        (b'copy result.bin temp.bin', copied), (b'erase temp.bin', b''),
        (b'echo first>log.txt', b''), (b'echo second>>log.txt', b''),
        (b'type log.txt', b'first\r\nsecond\r\n'),
        (b'hello>log.txt', b''), (b'type log.txt', b'Hello from a DOS program\r\n'),
    ]
    if variant == 'native':
        cases.extend([
            (b'cooked<keys.txt', b'a       b\rxy\r\nok      done\r\n'),
            (b'type keys.txt|cooked', b'a       b\rxy\r\nok      done\r\n'),
            (b'bindings>first.txt', b'Err\r\nCon\r\n'),
            (b'type first.txt', b'First\r\n'), (b'type second.txt', b'Second!\r\n'),
            (b'process', b'Process passed\r\n'),
            (b'bios', b'BIOS passed\r\n'),
            (b'drives', b'Drive passed\r\n'),
            (b'path', b'No Path\r\n'), (b'md bin', b''),
            (b'copy hello.com bin\\howdy.com', copied), (b'path \\BIN', b''),
            (b'howdy', b'Hello from a DOS program\r\n'), (b'path ;', b''),
            (b'howdy', b'Bad command or file name\r\n'),
            (b'readme.txt', b'Bad command or file name\r\n'),
            (b'mkdir test', b''), (b'cd test', b''), (b'cd', b'A:\\TEST\r\n'),
            (b'echo subdirectory>n.txt', b''), (b'cd..', b''),
            (b'type test\\n.txt', b'subdirectory\r\n'),
            (b'rd test', b'Invalid path, not directory,\r\nor directory not empty\r\n'),
            (b'del test\\n.txt', b''), (b'rmdir test', b''), (b'set txt=value', b''),
            (b'echo %txt%', b'value\r\n'), (b'params one two', b'one\r\ntwo\r\n'),
            (b'services', b'Services passed\r\n'), (b'type result.dat>saved.dat', b''),
            (b'if not exist absent.txt echo absent', b'absent\r\n'),
        ])
    if upstream:
        cases.extend([
            (b'attrib.exe +r readme.txt', b''),
            (b'attrib.exe readme.txt', b'  A    R  A:\\README.TXT\r\n'),
            (b'attrib.exe -r readme.txt', b''),
            (b'convert', b'Usage: Convert [file]\r\n'), (b'exe2bin.exe', b'File not found\r\n'),
        ])
    volume = boot(folder, disk, cases, variant)
    if disk.read_bytes() != original or volume[512:5120] != volume[5120:9728]:
        raise RuntimeError('unexpected host disk update or mismatched mirrors')
    disk.write_bytes(volume)
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    for name, expected in [('SEED.BIN', SEED), ('RESULT.BIN', SEED),
                           ('LOG.TXT', b'Hello from a DOS program\r\n')]:
        data = subprocess.check_output(['mtype', '-i', disk, '::' + name])
        if data != expected:
            raise RuntimeError(f'bad file contents in {name}')
    if variant == 'native':
        for name in ('RESULT.DAT', 'SAVED.DAT'):
            if subprocess.check_output(['mtype', '-i', disk, '::' + name]) != b'ABCD':
                raise RuntimeError(f'truncated contents differ in {name}')
    # loop the first cluster of the seed file back to itself in both mirrors
    cycle = bytearray(original)
    entry = next(i for i in range(0x2600, 0x4200, 32) if cycle[i:i+11] == b'SEED    BIN')
    head = int.from_bytes(cycle[entry+26:entry+28], 'little')
    for table in (512, 5120):
        pos = table + head + head // 2
        old = int.from_bytes(cycle[pos:pos+2], 'little')
        shift = 4 * (head % 2)
        link = (old & ~(4095 << shift)) | (head << shift)
        cycle[pos:pos+2] = link.to_bytes(2, 'little')
    disk.write_bytes(cycle)
    if boot(folder, disk, [(b'copy seed.bin cycle.bin', b'File not found\r\n')], variant) != cycle:
        raise RuntimeError('copy changed a cyclic chain')
    broken = bytearray(original)
    broken[5124] ^= 1
    disk.write_bytes(broken)
    if boot(folder, disk, [], variant) != broken:
        raise RuntimeError('mount changed a damaged volume')
    print(f'{variant} passed {len(cases)} commands plus cycle and mount checks')


if __name__ == '__main__':
    import sys
    for target in sys.argv[1:] or ('native', 'assembly'):
        subprocess.run(['scripts/build.sh', target], cwd=ROOT, check=True)
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='boot-') as name:
            exercise(Path(name), target)
