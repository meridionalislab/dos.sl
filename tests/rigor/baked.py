"""boot the standalone qcow2 and verify both temporary and persistent writes."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from images import ROOT
from prebuilt import launch


def exercise(folder, source):
    (folder / 'scripts').mkdir()
    shutil.copy2(ROOT / 'scripts/launch.sh', folder / 'scripts/launch.sh')
    (folder / 'launch.sh').symlink_to('scripts/launch.sh')
    image = folder / 'ms-dos.qcow2'
    shutil.copyfile(source, image)
    original = image.read_bytes()
    info = json.loads(subprocess.check_output(['qemu-img', 'info', '--output=json', image]))
    assert info['format'] == 'qcow2' and 'backing-filename' not in info
    assert info['virtual-size'] == 4 * 1024 * 1024
    subprocess.run(['qemu-img', 'check', '-f', 'qcow2', image], check=True)
    launch(folder, launcher='launch.sh', cases=[
        (b'hello', b'Hello from a DOS program\r\n'),
        (b'readfile', b'MS-DOS 4.00 on AMD64\r\n'),
        (b'echo private>tmp.txt', b'')])
    assert image.read_bytes() == original and not (folder / 'bin').exists()
    launch(folder, '--persist', launcher='launch.sh', cases=[
        (b'if exist tmp.txt echo stale', b''), (b'echo saved>keep.txt', b'')])
    launch(folder, '--persist', launcher='launch.sh', cases=[(b'type keep.txt', b'saved\r\n')])
    assert image.read_bytes() == original
    saved = folder / 'bin/drive.qcow2'
    raw = folder / 'saved.raw'
    subprocess.run(['qemu-img', 'check', '-f', 'qcow2', saved], check=True)
    subprocess.run(['qemu-img', 'convert', '-f', 'qcow2', '-O', 'raw', saved, raw], check=True)
    subprocess.run(['fsck.fat', '-n', raw], check=True)
    assert subprocess.check_output(['mtype', '-i', raw, '::KEEP.TXT']) == b'saved\r\n'
    print('QCOW2 booted from IDE and preserved writes only on the private persistent copy')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work), Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'ms-dos.qcow2')
