#!/usr/bin/python3 -I
# Holds the folders on the path to a website folder in place while OpenLiteSpeed serves it.
#
# OpenLiteSpeed reads the owner of a website folder once, when it loads, and trusts that path
# afterwards. Each folder on the way (/home/<user>/sites, .../sites/<domain> and the folders of the
# website folder itself) gets a bind mount onto itself: the kernel then refuses to rename, remove or
# replace it ("Device or resource busy"), so the path OpenLiteSpeed loads is always the account's own
# folder. The folders are opened one by one without following links, as root; nothing in the
# account's files is read or changed.
#
#   pins.py pin <user> <sites/domain/folder>   hold every folder of that path (fails on a link or
#                                              a folder that is not the account's)
#   pins.py keep <path>...                     let go of every hold made here that is not listed
#   pins.py list                               the holds made here
import ctypes, fcntl, os, pwd, re, sys

STATE = os.path.join(os.environ.get("LP_DATA_DIR", "/var/lib/litepanel-addons/data/litespeed"), "pins")
MS_BIND = 4096
MNT_DETACH = 2
UMOUNT_NOFOLLOW = 8
OPEN = os.O_PATH | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
libc = ctypes.CDLL(None, use_errno=True)
libc.mount.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_ulong, ctypes.c_void_p]
libc.umount2.argtypes = [ctypes.c_char_p, ctypes.c_int]


class Refused(Exception):
    pass


def mnt_id(fd):
    with open(f"/proc/self/fdinfo/{fd}") as f:
        for line in f:
            if line.startswith("mnt_id:"):
                return int(line.split()[1])
    raise Refused("this system does not tell mount ids")


def boot_id():
    with open("/proc/sys/kernel/random/boot_id") as f:
        return f.read().strip()


def mounts():
    """mount id -> mount point, from this process's view."""
    out = {}
    with open("/proc/self/mountinfo") as f:
        for line in f:
            p = line.split()
            out[int(p[0])] = re.sub(r"\\([0-7]{3})", lambda m: chr(int(m.group(1), 8)), p[4])
    return out


def load():
    """[(mount id, path)] made since this boot; older entries are dropped (ids start again at boot)."""
    try:
        with open(STATE) as f:
            lines = f.read().split("\n")
    except FileNotFoundError:
        return []
    if not lines or lines[0] != boot_id():
        return []
    out = []
    for line in lines[1:]:
        i, _, path = line.partition(" ")
        if i.isdigit() and path:
            out.append((int(i), path))
    return out


def save(entries):
    tmp = STATE + ".new"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(boot_id() + "\n" + "".join(f"{i} {p}\n" for i, p in entries))
    os.replace(tmp, STATE)


def mount_self(fd):
    p = f"/proc/self/fd/{fd}".encode()
    if libc.mount(p, p, None, MS_BIND, None) != 0:
        e = ctypes.get_errno()
        raise Refused(f"bind mount failed: {os.strerror(e)}")


def unmount(mid, path):
    """Lets go of one hold: only when that path still leads to the mount made here."""
    if mid not in mounts():
        return True
    try:
        fd = os.open(path, OPEN)
    except OSError:
        fd = -1
    try:
        if fd >= 0 and mnt_id(fd) == mid:
            if libc.umount2(f"/proc/self/fd/{fd}".encode(), MNT_DETACH) == 0:
                return True
    finally:
        if fd >= 0:
            os.close(fd)
    print(f"Could not release {path}", file=sys.stderr)
    return False


def pin(user, rel, entries):
    parts = rel.split("/")
    if not parts or any(p in ("", ".", "..") or not re.fullmatch(r"[A-Za-z0-9._-]+", p) for p in parts):
        raise Refused(f"invalid path {rel}")
    uid = pwd.getpwnam(user).pw_uid
    home = f"/home/{user}"
    try:
        fd = os.open(home, OPEN)
    except OSError as e:
        raise Refused(f"{home}: {e.strerror or e}")
    if os.fstat(fd).st_uid != uid:
        os.close(fd)
        raise Refused(f"{home} does not belong to {user}")
    path = home
    try:
        for part in parts:
            path = f"{path}/{part}"
            try:
                c = os.open(part, OPEN, dir_fd=fd)
            except OSError:
                raise Refused(f"{path} is a link or not a folder")
            st = os.fstat(c)
            if st.st_uid != uid:
                os.close(c)
                raise Refused(f"{path} does not belong to {user}")
            if mnt_id(c) == mnt_id(fd):
                # Not held yet: a bind mount onto this very folder (the descriptor, not the name).
                mount_self(c)
                os.close(c)
                c = os.open(part, OPEN, dir_fd=fd)
                n = os.fstat(c)
                new = mnt_id(c)
                if new == mnt_id(fd) or (n.st_dev, n.st_ino) != (st.st_dev, st.st_ino):
                    # The folder was moved away just before: undo the hold where it went.
                    os.close(c)
                    for name in os.listdir(f"/proc/self/fd/{fd}"):
                        try:
                            o = os.open(name, OPEN, dir_fd=fd)
                        except OSError:
                            continue
                        s = os.fstat(o)
                        if (s.st_dev, s.st_ino) == (st.st_dev, st.st_ino) and mnt_id(o) != mnt_id(fd):
                            libc.umount2(f"/proc/self/fd/{o}".encode(), MNT_DETACH)
                        os.close(o)
                    raise Refused(f"{path} changed while it was checked")
                entries.append((new, path))
            os.close(fd)
            fd = c
    finally:
        os.close(fd)


def main():
    if len(sys.argv) < 2:
        sys.exit("usage: pins.py pin <user> <path> | keep <path>... | list")
    os.makedirs(os.path.dirname(STATE), mode=0o700, exist_ok=True)
    lock = os.open(STATE + ".lock", os.O_WRONLY | os.O_CREAT, 0o600)
    fcntl.flock(lock, fcntl.LOCK_EX)
    entries = load()
    live = mounts()
    entries = [(i, p) for i, p in entries if live.get(i) == p]
    cmd = sys.argv[1]
    rc = 0
    try:
        if cmd == "pin" and len(sys.argv) == 4:
            try:
                pin(sys.argv[2], sys.argv[3], entries)
            except (Refused, KeyError) as e:
                print(e, file=sys.stderr)
                rc = 1
        elif cmd == "keep":
            want = set(sys.argv[2:])
            # Deepest first: a folder is let go only after the ones inside it.
            for i, p in sorted(entries, key=lambda e: -e[1].count("/")):
                if p not in want and unmount(i, p):
                    entries.remove((i, p))
        elif cmd == "list":
            for i, p in entries:
                print(p)
        else:
            sys.exit("usage: pins.py pin <user> <path> | keep <path>... | list")
    finally:
        save(entries)
    sys.exit(rc)


main()
