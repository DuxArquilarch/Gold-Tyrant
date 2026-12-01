#!/usr/bin/env python3
import argparse
import os
import secrets
import stat
import sys

DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
FILE = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK

def parts(path):
    p = path.split("/")
    if path.startswith("/") or not p or any(x in ("", ".", "..") for x in p):
        raise ValueError("caminho relativo inválido")
    return p

def walk(fd, names, create=False):
    cur = os.dup(fd)
    try:
        for name in names:
            try:
                nxt = os.open(name, DIR, dir_fd=cur)
            except FileNotFoundError:
                if not create:
                    raise
                os.mkdir(name, 0o700, dir_fd=cur)
                os.fsync(cur)
                nxt = os.open(name, DIR, dir_fd=cur)
            os.close(cur)
            cur = nxt
        return cur
    except Exception:
        os.close(cur)
        raise

def parent(fd, path, create=False):
    p = parts(path)
    return walk(fd, p[:-1], create), p[-1]

def open_regular(fd, name):
    f = os.open(name, FILE, dir_fd=fd)
    if not stat.S_ISREG(os.fstat(f).st_mode):
        os.close(f)
        raise ValueError("não é arquivo regular")
    return f

def atomic_copy(src, dstfd, name):
    st = os.fstat(src)
    if not stat.S_ISREG(st.st_mode):
        raise ValueError("origem não é arquivo regular")
    tmp = ".gt-tmp-" + secrets.token_hex(12)
    out = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=dstfd)
    try:
        os.lseek(src, 0, os.SEEK_SET)
        while True:
            data = os.read(src, 1024 * 1024)
            if not data:
                break
            view = memoryview(data)
            while view:
                n = os.write(out, view)
                view = view[n:]
        os.fchmod(out, stat.S_IMODE(st.st_mode))
        os.utime(out, ns=(st.st_atime_ns, st.st_mtime_ns))
        os.fsync(out)
        os.close(out)
        out = -1
        os.rename(tmp, name, src_dir_fd=dstfd, dst_dir_fd=dstfd)
        os.fsync(dstfd)
    except Exception:
        if out >= 0:
            os.close(out)
        try:
            os.unlink(tmp, dir_fd=dstfd)
        except FileNotFoundError:
            pass
        raise

def append_log(rootfd, path, value):
    d, name = parent(rootfd, path)
    try:
        f = os.open(name, os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o600, dir_fd=d)
        try:
            if not stat.S_ISREG(os.fstat(f).st_mode):
                raise ValueError("diário inválido")
            data = (value + "\n").encode()
            pos = 0
            while pos < len(data):
                pos += os.write(f, data[pos:])
            os.fsync(f)
        finally:
            os.close(f)
        os.fsync(d)
    finally:
        os.close(d)

def install(a):
    home = os.open(a.home, DIR)
    repo = os.open(a.repo, DIR)
    try:
        sd, sn = parent(repo, a.source)
        dd, dn = parent(home, a.dest, True)
        snap = walk(home, parts(a.snapshot))
        try:
            src = open_regular(sd, sn)
            try:
                try:
                    old = open_regular(dd, dn)
                except FileNotFoundError:
                    append_log(snap, "criados.lst", a.dest)
                else:
                    try:
                        bd, bn = parent(snap, "files/" + a.dest, True)
                        try:
                            atomic_copy(old, bd, bn)
                        finally:
                            os.close(bd)
                    finally:
                        os.close(old)
                    append_log(snap, "sobrescritos.lst", a.dest)
                atomic_copy(src, dd, dn)
            finally:
                os.close(src)
        finally:
            os.close(sd)
            os.close(dd)
            os.close(snap)
    finally:
        os.close(repo)
        os.close(home)

def rollback(a):
    home = os.open(a.home, DIR)
    try:
        snap = walk(home, parts(a.snapshot))
        try:
            if a.kind == "restore":
                srcd, srcn = parent(snap, "files/" + a.dest)
                try:
                    src = open_regular(srcd, srcn)
                    try:
                        dstd, dstn = parent(home, a.dest, True)
                        try:
                            atomic_copy(src, dstd, dstn)
                        finally:
                            os.close(dstd)
                    finally:
                        os.close(src)
                finally:
                    os.close(srcd)
            else:
                dstd, dstn = parent(home, a.dest)
                try:
                    try:
                        st = os.stat(dstn, dir_fd=dstd, follow_symlinks=False)
                    except FileNotFoundError:
                        return
                    if not stat.S_ISREG(st.st_mode):
                        raise ValueError("destino não é arquivo regular")
                    os.unlink(dstn, dir_fd=dstd)
                    os.fsync(dstd)
                finally:
                    os.close(dstd)
            append_log(snap, "rollback.log", a.kind + " " + a.dest)
        finally:
            os.close(snap)
    finally:
        os.close(home)

def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    i = sub.add_parser("install")
    i.add_argument("--home", required=True)
    i.add_argument("--repo", required=True)
    i.add_argument("--snapshot", required=True)
    i.add_argument("--source", required=True)
    i.add_argument("--dest", required=True)
    r = sub.add_parser("rollback")
    r.add_argument("--home", required=True)
    r.add_argument("--snapshot", required=True)
    r.add_argument("--dest", required=True)
    r.add_argument("--kind", choices=("restore", "delete"), required=True)
    a = p.parse_args()
    (install if a.cmd == "install" else rollback)(a)

if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print("gt-safe-fs:", e, file=sys.stderr)
        sys.exit(1)
