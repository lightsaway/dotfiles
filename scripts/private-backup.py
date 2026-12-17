"""Encrypt explicitly named private settings in memory. Never archive the key."""
import base64
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

os.umask(0o077)
home = Path.home().resolve()
keys = home / ".config/dotfiles"
key = keys / "backup.key"
store = home / ".local/state/dotfiles/private"
allowed = re.compile(r"\.extra|\.gitconfig-[a-zA-Z0-9_.-]+")
limit = 8 * 1024 * 1024


def require(value, message):
    if not value:
        raise SystemExit(message)


def safe(path):
    require(path.resolve() == path and not path.is_symlink(), f"Refusing symlink: {path}")
    require(not path.is_relative_to((home / ".dotfiles").resolve()), "Keep private data outside the checkout")


def read_key(create=False):
    safe(key)
    if not key.exists() and create:
        require(not any(store.glob("*.age")), "Restore backup.key before creating more backups")
        keys.mkdir(parents=True, exist_ok=True, mode=0o700)
        subprocess.run(["age-keygen", "-o", key], check=True, stderr=subprocess.PIPE)
        print(f"Save an offline copy of {key} separately from your backups.")
    require(key.is_file() and not key.stat().st_mode & 0o077, "Missing backup.key or permissions wider than 0600")
    return subprocess.check_output(["age-keygen", "-y", key], text=True).strip()


def decrypt(path):
    safe(path)
    require(path.is_file() and path.stat().st_size <= limit * 2, "Invalid backup file")
    raw = subprocess.check_output(["age", "-d", "-i", key, path])
    record = json.loads(raw)
    require(record.get("version") == 1 and isinstance(record.get("files"), dict), "Invalid backup")
    files = {}
    for name, data in record["files"].items():
        require(allowed.fullmatch(name), "Unexpected backup member")
        files[name] = base64.b64decode(data, validate=True)
    require(files and sum(map(len, files.values())) <= limit, "Empty or oversized backup")
    return files


def backup():
    safe(store)
    files = {}
    for path in sorted(home.iterdir()):
        if allowed.fullmatch(path.name):
            safe(path)
            require(path.is_file() and path.stat().st_size <= limit, f"Unexpected file: {path}")
            files[path.name] = path.read_bytes()
    require(files and sum(map(len, files.values())) <= limit, "No settings to back up or total over 8 MiB")
    recipient = read_key(create=True)
    payload = json.dumps(dict(version=1, files={
        name: base64.b64encode(data).decode() for name, data in files.items()
    })).encode()
    store.mkdir(parents=True, exist_ok=True, mode=0o700)
    with tempfile.NamedTemporaryFile(dir=store) as tmp:
        subprocess.run(["age", "-r", recipient], input=payload, stdout=tmp, check=True)
        tmp.flush()
        os.fsync(tmp.fileno())
        require(decrypt(Path(tmp.name)) == files, "Backup verification failed")
        from datetime import datetime, timezone
        stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
        out = store / (stamp + ".age")
        os.link(tmp.name, out)
    print(f"Verified {len(files)} encrypted files in {out}")


def restore(args, check=False):
    apply = "--apply" in args
    if apply:
        args.remove("--apply")
    require(len(args) <= 1 and not any(a.startswith("-") for a in args), "restore [archive.age] [--apply]")
    safe(store)
    read_key()
    if args:
        archive = Path(args[0]).absolute()
    else:
        archive = max(store.glob("*.age"), default=None)
        require(archive, "No private backups found")
    files = decrypt(archive)
    missing = []
    changed = []
    for name, data in files.items():
        path = home / name
        safe(path)
        if not path.exists():
            missing.append(path)
            print("Missing", path)
        elif not path.is_file() or path.read_bytes() != data:
            changed.append(path)
            print("Keep modified", path)
        else:
            print("Unchanged", path)
    if check:
        new = [p.name for p in home.iterdir() if allowed.fullmatch(p.name) and p.name not in files]
        for name in sorted(new):
            print("Not backed up", name)
        if missing or changed or new:
            raise SystemExit("Backup differs. Review dot restore before making a new backup.")
        return
    if not apply:
        print("Preview only. Add --apply to restore missing files.")
        return
    require(not changed, "Resolve modified files before restoring. Nothing overwritten.")
    for path in missing:
        with tempfile.NamedTemporaryFile(dir=home) as tmp:
            tmp.write(files[path.name])
            tmp.flush()
            os.fsync(tmp.fileno())
            os.link(tmp.name, path)


if sys.argv[1:] == ["backup"]:
    backup()
elif sys.argv[1:] == ["check"]:
    require(any(store.glob("*.age")), "No backups yet. Run dot backup.")
    restore([], check=True)
elif sys.argv[1:2] == ["restore"]:
    restore(sys.argv[2:])
else:
    raise SystemExit("Expected backup or restore [file.age] [--apply]")
