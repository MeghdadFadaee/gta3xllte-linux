"""Copy only the ARM64 utilities and their shared library dependencies."""
import re
import shutil
import subprocess
import sys
from pathlib import Path

src, root = map(Path, sys.argv[1:])
arch = Path('lib/aarch64-linux-gnu')


def copy(source, dest):
    path = (src / source).resolve(strict=True)
    path.relative_to(src)
    target = root / dest
    if target.exists():
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(path, target)
    target.chmod(0o755)
    dynamic = subprocess.check_output(['llvm-readelf', '-d', path], text=True)
    for name in re.findall(r'\(NEEDED\).*?\[([^]]+)\]', dynamic):
        copy('usr' / arch / name, arch / name)


copy('usr' / arch / 'ld-linux-aarch64.so.1', 'lib/ld-linux-aarch64.so.1')
for tool in ('bin/bash bin/grep bin/gzip bin/tar bin/ip bin/ssh-keygen sbin/sshd '
             'lib/openssh/sshd-auth lib/openssh/sshd-session sbin/blkid sbin/blockdev').split():
    copy('usr/' + tool, 'usr/' + tool)
for tool in 'sha256sum head stat mktemp'.split():
    copy('usr/bin/gnu' + tool, 'usr/bin/' + tool)

if (root / 'boot/install-emmc-root').exists():
    for tool in 'sbin/e2fsck bin/lsblk bin/mountpoint'.split():
        copy('usr/' + tool, 'usr/' + tool)
    for tool in 'mkdir mv install chown chmod sync rmdir dirname uname'.split():
        copy('usr/bin/gnu' + tool, 'bin/' + tool)
