"""Handle narrowly scoped caches that lack a portable native cleanup command."""
import os
from pathlib import Path
import re
import shutil
import sys

action, target = sys.argv[1:]
if action not in ("preview", "apply"):
    raise SystemExit("Invalid action")
home = Path.home()
xdg = Path(os.environ.get("XDG_CACHE_HOME") or home / ".cache")
mac = home / "Library/Caches"
if target in ("zig", "playwright") and xdg not in (home / ".cache", mac):
    raise SystemExit("Refusing a redirected XDG cache root")


def check(path):
    # Resolve the anchor first for macOS /var -> /private/var and similar aliases.
    try:
        rel = path.relative_to(home)
    except ValueError:
        raise SystemExit(f"Outside allowed directory: {path}")
    if not rel.parts or ".." in rel.parts or path.resolve() != home.resolve() / rel:
        raise SystemExit(f"Unsafe or symlinked cache: {path}")


def clean_children(root, pattern, marker=None):
    check(root)
    if not root.is_dir():
        print(f"No cache at {root}")
        return
    entries = [p for p in sorted(root.iterdir()) if re.fullmatch(pattern, p.name) and p.is_dir()]
    if not entries:
        print(f"No matching cache entries at {root}")
        return
    if marker and (not (root / marker).is_dir() or (root / marker).is_symlink()):
        raise SystemExit(f"Missing cache marker: {marker}")
    for entry in entries:
        check(entry)
    for entry in entries:
        print("Remove" if action == "apply" else "Candidate", entry, flush=True)
        if action == "apply":
            shutil.rmtree(entry)


if target == "cargo":
    registry = home / ".cargo/registry"
    check(registry)
    tag = registry / "CACHEDIR.TAG"
    if tag.is_symlink() or not tag.is_file() or not tag.read_bytes().startswith(b"Signature: 8a477f597d28d172789f06886806bc55"):
        raise SystemExit("Missing Cargo registry signature")
    archives = registry / "cache"
    check(archives)
    entries = list(archives.glob("*/*.crate"))
    for entry in entries:
        check(entry)
        if not entry.is_file() or not re.fullmatch(r".+-[0-9a-f]{16}", entry.parent.name):
            raise SystemExit(f"Unexpected crate path: {entry}")
    print(f"{len(entries)} downloaded crate archives in {archives}")
    if action == "apply":
        for entry in entries:
            entry.unlink()
elif target == "playwright":
    root = mac if sys.platform == "darwin" else xdg
    clean_children(root / "ms-playwright", r"(chromium|chromium_headless_shell|firefox|webkit|ffmpeg)-[0-9]+", ".links")
elif target == "xcode":
    if sys.platform != "darwin":
        raise SystemExit("Xcode requires macOS")
    clean_children(home / "Library/Developer/Xcode/DerivedData",
                   r"(ModuleCache|SDKStatCaches|SymbolCache)\.noindex")
elif target == "zig":
    root = xdg / "zig"
    clean_children(root, r"b|h|o|z|tmp", "h")
else:
    raise SystemExit("Unknown cache")
if action == "preview":
    print(f"Preview only. Run cache {target} --apply to execute.")
