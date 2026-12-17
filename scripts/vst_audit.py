"""Read Mac VST metadata and optionally match Live set IDs without loading plug-ins."""
import argparse
from collections import Counter, defaultdict
import gzip
import hashlib
import os
from pathlib import Path
import plistlib
import re
import shutil
import sqlite3
import subprocess
import sys
from xml.parsers import expat
import zlib

HOME = Path.home()
ROOTS = [base / "Library/Audio/Plug-Ins" / fmt
         for base in (Path("/"), HOME) for fmt in ("VST", "VST3")]
DATABASE = HOME / "Library/Application Support/Ableton/Live Database/Live-plugins-1.db"


def inspect_bundle(path):
    with (path / "Contents/Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    binary = path / "Contents/MacOS" / info["CFBundleExecutable"]
    arch = subprocess.check_output(["lipo", "-archs", str(binary)], text=True,
                                   stderr=subprocess.DEVNULL).split()
    version = info.get("CFBundleShortVersionString") or info.get("CFBundleVersion") or "?"
    if "arm64" in arch or "arm64e" in arch:
        kind = "Universal" if "x86_64" in arch else "ARM only"
    elif "x86_64" in arch:
        kind = "Intel only"
    else:
        kind = "Unknown"
    return version, kind


def inventory(roots, errors):
    bundles = {}

    def walk(directory):
        try:
            for path in directory.iterdir():
                if path.suffix.lower() in (".vst", ".vst3"):
                    try:
                        bundles[path.resolve()] = inspect_bundle(path)
                    except (OSError, ValueError, KeyError, plistlib.InvalidFileException,
                            subprocess.CalledProcessError, expat.ExpatError) as exc:
                        errors.append(f"{path}: {exc}")
                elif not path.is_symlink() and path.is_dir():
                    walk(path)
        except OSError as exc:
            errors.append(str(exc))

    for root in roots:
        walk(root)
    return bundles


def plugin_index(database, bundles):
    """Use Live's scanned identifiers, never guess based on a similar display name."""
    db = sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)
    ids = defaultdict(set)
    try:
        for dev, path in db.execute("""
                SELECT dev_identifier, path FROM plugins JOIN plugin_modules USING(module_id)
                WHERE dev_identifier LIKE 'device:vst%'"""):
            match = re.match(r"device:(vst3?):[^:]+:([^?]+)", dev)
            if not match or not path:
                continue
            fmt, uid = match.groups()
            if fmt == "vst":
                uid = str(int(uid) & 0xffffffff)
            else:
                uid = uid.lower().replace("-", "")
            bundle = Path(path).resolve()
            if bundle in bundles:
                ids[fmt, uid].add(bundle)
    finally:
        db.close()
    if not ids:
        raise ValueError("No scanned VST IDs matched. Check the Live database and plug-in paths.")
    return ids


def set_ids(raw):
    """Read IDs only. Ignore audio data, device state and unrelated XML fields."""
    data = gzip.decompress(raw) if raw.startswith(b"\x1f\x8b") else raw
    if b"<Ableton" not in data[:4096] or b"</Ableton>" not in data[-4096:]:
        raise ValueError("Invalid Live set")
    ids = set()
    # Avoid decoding large preset blobs or building the full Live DOM.
    for tag, fmt in ((b"VstPluginInfo", "vst"), (b"Vst3PluginInfo", "vst3")):
        pos = 0
        while True:
            start = data.find(b"<" + tag, pos)
            if start == -1:
                break
            pos = data.index(b"</" + tag + b">", start)
            if fmt == "vst":
                match = re.search(rb'<UniqueId\s+Value="(-?\d+)"', data[start:pos])
                if not match:
                    raise ValueError("Missing VST2 identifier")
                uid = str(int(match[1]) & 0xffffffff)
            else:
                block = data.rindex(b"<Uid>", start, pos)
                fields = dict(re.findall(rb'<Fields\.(\d)\s+Value="(-?\d+)"', data[block:pos]))
                uid = "".join(f"{int(fields[i]) & 0xffffffff:08x}" for i in (b"0", b"1", b"2", b"3"))
            ids.add((fmt, uid))
    return ids


def scan_projects(roots, index, intel, errors, details):
    seen = set()
    counts = Counter()
    affected = unmatched = 0
    for root in roots:
        for base, dirs, files in os.walk(root, onerror=lambda exc: errors.append(str(exc))):
            dirs[:] = sorted(d for d in dirs if d not in ("Backup", "Samples", "Ableton Project Info", ".git"))
            for filename in sorted(files):
                if not filename.lower().endswith(".als") or filename.startswith("._"):
                    continue
                path = Path(base) / filename
                try:
                    raw = path.read_bytes()
                    digest = hashlib.sha256(raw).digest()
                    if digest in seen:
                        continue
                    keys = set_ids(raw)
                except (OSError, EOFError, zlib.error, ValueError, KeyError) as exc:
                    errors.append(f"{path}: {exc}")
                    continue
                seen.add(digest)
                hits = {p for k in keys for p in index.get(k, ()) if p in intel}
                counts.update(hits)
                affected += bool(hits)
                unmatched += any(k not in index for k in keys)
                if details and hits:
                    print(f"{path}  {' | '.join(p.name for p in sorted(hits))}")
    print(f"Distinct sets: {len(seen)} · Sets with Intel-only VSTs: {affected} · "
          f"Sets with unmatched IDs: {unmatched}")
    return counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", action="append", type=Path, help="replace default VST folders (repeatable)")
    parser.add_argument("--projects", action="append", type=Path, help="scan .als files (repeatable)")
    parser.add_argument("--database", type=Path, default=DATABASE)
    parser.add_argument("--details", action="store_true", help="include file paths and evidence URLs")
    args = parser.parse_args()
    if not shutil.which("lipo"):
        parser.error("Requires macOS lipo (Xcode Command Line Tools)")
    roots = args.root or [p for p in ROOTS if p.is_dir()]
    if not roots or any(not p.is_dir() for p in roots + (args.projects or [])):
        parser.error("Missing VST or project directory")
    notes = {}
    for line in Path(__file__).with_name("vst_support.tsv").read_text().splitlines():
        if line and not line.startswith("#"):
            names, hint, url = line.split("\t")
            for name in names.split("|"):
                notes[name] = (hint, url)
    errors = []
    bundles = inventory(roots, errors)
    kinds = Counter(kind for _, kind in bundles.values())
    print(f"{len(bundles)} VST bundles · " + " · ".join(f"{n} {k}" for k, n in sorted(kinds.items())))
    for p, (version, kind) in sorted(bundles.items()):
        if kind in ("ARM only", "Unknown"):
            print(f"{kind}: {p.name} {version}")
    intel = {p for p in bundles if bundles[p][1] == "Intel only"}
    counts = Counter()
    if args.projects:
        try:
            index = plugin_index(args.database, bundles)
        except (sqlite3.Error, ValueError) as exc:
            parser.error(f"Cannot match Live plug-ins using {args.database}: {exc}")
        print("Reading Live sets…", flush=True)
        counts = scan_projects(args.projects, index, intel, errors, args.details)
    if intel:
        print("Intel-only bundles · native options from offline notes, verify before replacing")
        if args.projects:
            print("Sets  Bundle                           Version    Migration notes")
        for p in sorted(intel, key=lambda p: (-counts[p], p.name.lower(), str(p))):
            hint, url = notes.get(p.name, ("Check vendor", ""))
            prefix = f"{counts[p]:4}  " if args.projects else ""
            print(f"{prefix}{p.name:32} {bundles[p][0]:10} {hint}")
            if args.details:
                print(f"  {p}  {url}")
    for error in errors:
        print(f"Skipped: {error}", file=sys.stderr)
    return int(bool(errors or kinds["Unknown"] or not bundles))


if __name__ == "__main__":
    sys.exit(main())
