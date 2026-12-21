"""Read one local, account-owned service profile per guard invocation."""
from contextlib import ExitStack
import hashlib
import os
import re
import stat


def require(ok):
    if not ok:
        raise ValueError('unverified profile')


def home_components(data, uid):
    require(data.endswith(b'\n') and b'\0' not in data)
    home = None
    for row in data[:-1].split(b'\n'):
        fields = row.split(b':')
        require(len(fields) == 7 and fields[0] and fields[2].isdigit() and fields[3].isdigit())
        if int(fields[2]) == uid:
            require(home is None)
            home = fields[5]
    require(home and home.startswith(b'/') and len(home) <= 4095)
    parts = home[1:].split(b'/')
    require(len(parts) <= 64 and not re.search(rb'[\x00-\x1f\x7f]', home))
    require(all(part not in (b'', b'.', b'..') for part in parts))
    return parts


def validate(service, pin, limit):
    require(0 < limit <= 255 and len(service) <= limit + 1)
    require(re.fullmatch(rb'[a-z][a-z0-9_-]*\n', service))
    require(pin == hashlib.sha256(service).hexdigest().encode('ascii') + b'\n')
    return service[:-1].decode('ascii')


def identity(s):
    # Reading can update atime. Compare the other metadata at nanosecond precision.
    return (s.st_dev, s.st_ino, s.st_mode, s.st_uid, s.st_gid, s.st_nlink,
            s.st_size, s.st_mtime_ns, s.st_ctime_ns)


class Snapshot:
    def __init__(self, stack, uid):
        self.stack = stack
        self.uid = uid
        self.entries = []

    def acquire(self, parent, name, *, directory=False, private=False):
        before = os.stat(name, dir_fd=parent, follow_symlinks=False)
        require(stat.S_ISDIR(before.st_mode) if directory else stat.S_ISREG(before.st_mode))
        if private:
            require(before.st_uid == self.uid)
            require(stat.S_IMODE(before.st_mode) == (0o700 if directory else 0o600))
        else:
            require(before.st_uid in (0, self.uid) and not before.st_mode & 0o022)
        if not directory:
            require(before.st_nlink == 1)
        flags = os.O_NOFOLLOW | os.O_NONBLOCK | os.O_NOCTTY
        flags |= (os.O_PATH | os.O_DIRECTORY) if directory else os.O_RDONLY
        fd = os.open(name, flags, dir_fd=parent)
        self.stack.callback(os.close, fd)
        require(identity(os.fstat(fd)) == identity(before))
        self.entries.append((parent, name, fd, identity(before)))
        return fd

    def read(self, parent, name, limit, *, private=True):
        fd = self.acquire(parent, name, private=private)
        meta = os.fstat(fd)
        if not private:
            require(meta.st_uid == 0)
        require(meta.st_size <= limit)
        data = bytearray()
        while True:
            block = os.read(fd, limit + 1 - len(data))
            if not block:
                break
            data.extend(block)
            require(len(data) <= limit)
        require(len(data) == meta.st_size)
        return bytes(data)

    def verify(self):
        for parent, name, fd, original in reversed(self.entries):
            require(identity(os.fstat(fd)) == original)
            require(identity(os.stat(name, dir_fd=parent, follow_symlinks=False)) == original)


def read_service():
    try:
        uid = os.geteuid()
        require(os.getuid() == uid)
        with ExitStack() as stack:
            view = Snapshot(stack, uid)
            root = view.acquire(None, '/', directory=True)
            etc = view.acquire(root, 'etc', directory=True)
            require(os.fstat(etc).st_uid == 0)
            accounts = view.read(etc, 'passwd', 1 << 20, private=False)
            home = root
            for part in home_components(accounts, uid):
                home = view.acquire(home, part, directory=True)
            profile = view.acquire(home, '.seat-safety', directory=True, private=True)
            limit = min(255, os.fpathconf(profile, 'PC_NAME_MAX'))
            require(limit > 0)
            service = view.read(profile, 'service', limit + 1)
            pin = view.read(profile, 'service.sha256', 65)
            token = validate(service, pin, limit)
            view.verify()
            return token
    except (OSError, ValueError, OverflowError):
        return None


# killguard: end of module
