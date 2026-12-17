"""Measure existing shared caches concurrently without following symlinks."""
import concurrent.futures
import os
from pathlib import Path
import shutil
import subprocess
import sys

home = Path.home()
cache = home / ".cache"
mac = home / "Library/Caches"
paths = {
    "npm": [home / ".npm/_cacache", cache / "npm/_cacache"],
    "bun": [home / ".bun/install/cache", cache / "bun/install/cache"],
    "bun-temp": [cache / "bun/@t@", mac / "bun/@t@"],
    "pnpm": [home / ".local/share/pnpm/store", home / "Library/pnpm/store"],
    "cargo": [home / ".cargo/registry/cache"],
    "zig": [cache / "zig"],
    "playwright": [mac / "ms-playwright", cache / "ms-playwright"],
    "xcode": [home / "Library/Developer/Xcode/DerivedData" / (name + ".noindex")
              for name in ("ModuleCache", "SDKStatCaches", "SymbolCache")],
    "go": [cache / "go-build", mac / "go-build"],
    "go-mod": [home / "golang/pkg/mod", home / "go/pkg/mod"],
    "uv": [cache / "uv", mac / "uv"],
    "yarn": [cache / "yarn/v6"],
    "yarn-mac": [mac / "Yarn/v6"],
    "Coursier": [mac / "Coursier", cache / "coursier"],
    "JetBrains": [mac / "JetBrains", cache / "JetBrains"],
}
inspect_only = {"Coursier", "JetBrains", "bun-temp"}


def measure(item):
    name, path = item
    result = subprocess.run(["du", "-sk", path], capture_output=True, text=True)
    if result.returncode:
        print(f"Could not measure {path}", file=sys.stderr)
        return 0, name, path
    return int(result.stdout.split()[0]), name, path


jobs = [(label, path) for label, group in paths.items() for path in group
        if path.is_dir() and path.resolve() == home.resolve() / path.relative_to(home)]
free = shutil.disk_usage(home).free / 1024**3
print(f"Home disk: {free:.1f} GiB free. Scanning {len(jobs)} shared directories...", flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
    rows = sorted(pool.map(measure, jobs), reverse=True)
for size, name, path in rows:
    label = name + (" *" if name in inspect_only else "")
    print(f"{size / 1024:10,.1f} MiB  {label:14} {path}")
print(f"Measured {sum(row[0] for row in rows) / 1024**2:.1f} GiB. * inspection only.")
print("Sizes include shared and active files. Use cache docker separately for engine usage.")
