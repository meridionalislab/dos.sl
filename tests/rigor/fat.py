from pathlib import Path
import os
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
SEED = bytes(range(256)) * 6
RESULT = bytes((7 * i + 11) % 256 for i in range(180000))


def check_volume(work, kernel, bits, size, sectors):
    disk = work / f'fat{bits}-{size}.img'
    memory = work / f'fat{bits}-{size}.ram'
    subprocess.run(['mkfs.fat', '--invariant', '-C', '-n', 'MSDOS', '-F', str(bits),
                    '-s', str(sectors), disk, str(size)], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['mcopy', '-i', disk, '-', '::SEED.BIN'], input=SEED, check=True)
    # retain guest ram so independent tools can examine the modified copy
    run = subprocess.run(['qemu-system-x86_64', '-accel', 'tcg', '-cpu', 'qemu64',
                          '-object', f'memory-backend-file,id=ram,size=64M,mem-path={memory},share=on',
                          '-machine', 'memory-backend=ram', '-m', '64M',
                          '-kernel', kernel, '-initrd', disk, '-display', 'none',
                          '-serial', 'none', '-monitor', 'none', '-nic', 'none', '-no-reboot',
                          '-debugcon', 'stdio', '-device', 'isa-debug-exit,iobase=0xf4,iosize=4'],
                         stdout=subprocess.PIPE, timeout=30)
    if run.returncode != 1 or run.stdout != b'\x00':
        raise SystemExit(f'fat{bits} boot failed {run.returncode} check {list(run.stdout)}')
    with memory.open('rb') as guest:
        guest.seek(0x1000000)
        volume = guest.read(size * 1024)
    disk.write_bytes(volume)
    sector = int.from_bytes(volume[11:13], 'little')
    table = int.from_bytes(volume[14:16], 'little') * sector
    stride = int.from_bytes(volume[22:24], 'little') * sector
    if volume[table:table + stride] != volume[table + stride:table + 2 * stride]:
        raise SystemExit(f'fat{bits} mirrors differ')
    subprocess.run(['fsck.fat', '-n', disk], check=True)
    for name, expected in [('SEED.BIN', SEED), ('RESULT.BIN', RESULT)]:
        actual = subprocess.check_output(['mtype', '-i', disk, '::' + name])
        if actual != expected:
            raise SystemExit(f'fat{bits} {name} has unexpected contents')
    print(f'fat{bits} passed at {size} KiB with {sectors} sectors per cluster')


def tool(variable, name):
    local = ROOT / 'bin/tools' / name
    fallback = Path('/code/C++/meridionalis/slang/bin/tools') / name
    return os.environ.get(variable, local if local.is_file() else fallback)


def check_rules():
    checker = tool('SLANGCHECK_LLVM', 'slangcheck-llvm')
    resources = 'arena-bytes heap-bytes region-bytes static-bytes threads coroutines handles'
    limits = [flag for key in resources.split() for flag in ('--limit', f'{key}=0')]
    for entry in ('', 'fat-bits', 'fat-end', 'fat-pack', 'fat-unpack', 'fcb-width', 'fcb-random-bytes',
                  'fcb-record', 'fcb-extent', 'fcb-next', 'fcb-byte-offset', 'fcb-room',
                  'fcb-count', 'fcb-boundary', 'fcb-status'):
        select = [f'--check-entry={entry}'] if entry else []
        check = subprocess.run([checker, '--backend=sysv', '--restricted', '--machine-code',
                                '--limit', 'call-depth=2', *limits, *select, 'src/proofs/fat.sl'],
                               cwd=ROOT, timeout=60)
        if check.returncode != 1:
            raise SystemExit(f'fat rules check failed {entry}')


def main():
    check_rules()
    compiler = tool('SLANGSC', 'slangsc')
    (ROOT / 'bin').mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='fat-') as name:
        work = Path(name)
        kernel = work / 'kernel'
        level = os.environ.get('OPT', 'flash')
        profile = level if level == 'flash' else '-' + level
        build = subprocess.run([compiler, profile, '--metal', '--generic-cpu',
                                '-o', kernel,
                                'tests/rigor/fat.sl'], cwd=ROOT, timeout=60)
        if build.returncode != 1:
            raise SystemExit('fat build failed')
        check_volume(work, kernel, 12, 1440, 1)
        check_volume(work, kernel, 12, 2880, 2)
        check_volume(work, kernel, 16, 4096, 1)


if __name__ == '__main__':
    main()
