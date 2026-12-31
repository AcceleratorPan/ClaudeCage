"""Upgrade replicas written by times=false. Never extract the incoming archive."""
import errno
import os
import stat
import sys
import tarfile
from contextlib import ExitStack
from decimal import Decimal
from pathlib import PurePosixPath


def align(archive, item):
    path = PurePosixPath(item.name)
    if not item.isfile() or not path.parts or path.is_absolute() or ".." in path.parts:
        return
    with ExitStack() as cleanup:
        parent = None
        for part in path.parts[:-1]:
            parent = os.open(part, os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=parent)
            cleanup.callback(os.close, parent)
        fd = os.open(path.name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
        cleanup.callback(os.close, fd)
        current = os.fstat(fd)
        if not stat.S_ISREG(current.st_mode) or current.st_nlink != 1 or current.st_size != item.size:
            return
        mtime = int(Decimal(item.pax_headers.get("mtime", item.mtime)) * 1_000_000_000)
        if current.st_mtime_ns == mtime:
            return
        with archive.extractfile(item) as src, open(fd, "rb", closefd=False) as dst:
            while chunk := src.read(1024 * 1024):
                if chunk != dst.read(len(chunk)):
                    return
        if os.fstat(fd).st_ctime_ns == current.st_ctime_ns:
            os.utime(fd, ns=(current.st_atime_ns, mtime))


with tarfile.open(fileobj=sys.stdin.buffer, mode="r|") as archive:
    for member in archive:
        try:
            align(archive, member)
        except OSError as exc:
            # A missing, renamed or inaccessible counterpart is left to Unison.
            if exc.errno not in (errno.ENOENT, errno.EACCES, errno.ENOTDIR, errno.ELOOP, errno.EPERM):
                raise
