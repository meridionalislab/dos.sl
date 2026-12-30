"""boot the launcher with a kernel, a guest disk and no build tree."""

from pathlib import Path
import shutil
import subprocess
import tempfile

from images import ROOT, receive


def launch(folder, *args, cases=((b'hello', b'Hello from a DOS program\r\n'),), launcher='run.sh'):
    with subprocess.Popen([folder / launcher, *args], cwd=folder.parent, stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as guest:
        try:
            receive(guest, b'A>')
            for command, output in cases:
                guest.stdin.write(command + b'\r')
                guest.stdin.flush()
                actual = receive(guest, b'\r\nA>')
                assert actual == command + b'\r\n' + output + b'A>', (args, command, actual)
        finally:
            guest.terminate()
            guest.wait(timeout=5)


def missing(folder, path):
    result = subprocess.run([folder / 'run.sh'], cwd=folder, capture_output=True, timeout=5)
    assert result.returncode == 2 and path in result.stderr, result


def programs(folder):
    # this installation contains no compiler, build script or sample disk.
    # build the guest clients with public tools and follow the readme.
    disk = folder / 'bin/programs.img'
    subprocess.run(['mkfs.fat', '-C', '-F', '12', disk, '1440'], check=True)
    clients = []
    for name in ('greet', 'upper'):
        source = ROOT / f'user_programs/{name}.asm'
        binary = folder / f'bin/{name.upper()}.COM'
        subprocess.run(['nasm', '-f', 'bin', source, '-o', binary], check=True)
        if shutil.which('fasm'):
            expected = binary.read_bytes()
            binary.unlink()
            subprocess.run(['fasm', source, binary], check=True)
            assert binary.read_bytes() == expected, source
        clients.append(binary)
    subprocess.run(['mcopy', '-o', '-i', disk, *clients, '::/'], check=True)
    original = disk.read_bytes()
    cases = [(b'greet', b'Hello, world\r\n'), (b'greet Ada', b'Hello, Ada\r\n'),
             (b'greet Ada>note.txt', b''), (b'upper<note.txt', b'HELLO, ADA\r\n'),
             (b'if errorlevel 1 echo failed', b'')]
    for variant in ('native', 'assembly'):
        launch(folder, variant, 'bin/programs.img', cases=cases)
        assert disk.read_bytes() == original
    print('both kernels ran the README examples from a new FAT12 disk')


def exercise(folder):
    (folder / 'scripts').mkdir()
    (folder / 'bin').mkdir()
    shutil.copy2(ROOT / 'scripts/run.sh', folder / 'scripts/run.sh')
    (folder / 'run.sh').symlink_to('scripts/run.sh')
    missing(folder, b'bin/native.bin')
    for variant in ('native', 'assembly'):
        shutil.copyfile(ROOT / f'bin/{variant}.bin', folder / f'bin/{variant}.bin')
    missing(folder, b'bin/disk.img')
    programs(folder)
    sample = (ROOT / 'bin/disk.img').read_bytes()
    disk = folder / 'bin/user disk,1.img'
    disk.write_bytes(sample)
    for variant in ('native', 'assembly'):
        launch(folder, variant, 'bin/user disk,1.img')
        assert disk.read_bytes() == sample
    disk.rename(folder / 'bin/disk.img')
    launch(folder)
    launch(folder, '--assembly', '--persist')
    drive = folder / 'bin/drive.img'
    assert drive.is_file()
    subprocess.run(['mcopy', '-i', drive, '-', '::USER.TXT'], input=b'keep me', check=True)
    launch(folder, 'native', '--persist')
    assert subprocess.check_output(['mtype', '-i', drive, '::USER.TXT']) == b'keep me'
    assert (folder / 'bin/disk.img').read_bytes() == sample
    print('both prebuilt kernels ran HELLO.COM without a build tree')

    # each kernel can be supplied exactly once. a second compile would
    # fail because the first invocation consumed the replacement.
    compiler = folder / 'compile.sh'
    compiler.write_text('#!/bin/sh\nset -eu\ntest "$#" = 1\nmv "bin/$1.spare" "bin/$1.bin"\n')
    compiler.chmod(0o755)
    for variant in ('native', 'assembly'):
        kernel = folder / f'bin/{variant}.bin'
        kernel.rename(kernel.with_suffix('.spare'))
        if variant == 'assembly':
            kernel.touch()
        launch(folder, variant)
        launch(folder, variant)
    print('the launcher compiled each missing or empty kernel once')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as name:
        exercise(Path(name))
